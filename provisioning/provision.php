<?php

/*
 * Provisioning idempotent d'une instance Eziom (couche sur Relaticle, AGPL-3.0).
 *
 * Crée ou complète, sans jamais rien écraser ni supprimer de données :
 *   1. le compte du premier administrateur (e-mail vérifié, langue choisie) ;
 *   2. son espace de travail (sans assistant de démarrage) ;
 *   3. la configuration du gabarit : étapes du pipeline (posées une seule fois, ensuite elles sont au client),
 *      attributs personnalisés ;
 *   4. en option, un compte technique et un jeton d'API pour le service de connecteurs.
 *
 * Lancement (dans le conteneur app) :
 *   php eziom/provisioning/provision.php [--gabarit=standard] [--jeton-connecteurs] [--jeton-temporaire] [--dry-run]
 *
 * Paramètres lus dans l'environnement (fournis par Dokploy, jamais dans le dépôt) :
 *   EZIOM_ADMIN_EMAIL (obligatoire), EZIOM_ADMIN_NAME, EZIOM_ADMIN_PASSWORD,
 *   EZIOM_WORKSPACE_NAME, EZIOM_LOCALE (fr par défaut), EZIOM_GABARIT,
 *   EZIOM_CONNECTEURS_EMAIL (compte technique, défaut connecteurs@<domaine de APP_URL>).
 *
 * Code générique et publiable : aucune donnée ni règle propre à un client.
 * Il s'appuie sur les actions de l'application (CreateWorkspace, CreateCustomAttribute,
 * SetCustomAttributeOptions) pour respecter leurs validations et leurs événements.
 */

declare(strict_types=1);

use App\Actions\CustomAttributes\CreateCustomAttribute;
use App\Actions\CustomAttributes\SetCustomAttributeOptions;
use App\Actions\Jetstream\CreateWorkspace;
use App\Enums\WorkspaceRole;
use App\Models\CustomAttribute;
use App\Models\User;
use App\Models\Workspace;
use App\Support\CurrentWorkspace;
use App\Support\CustomAttributeOptionPlan;
use Illuminate\Contracts\Console\Kernel;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Relaticle\CustomAttributes\Enums\OptionCategory;

$base = dirname(__DIR__, 2);
require $base.'/vendor/autoload.php';
$app = require $base.'/bootstrap/app.php';
$app->make(Kernel::class)->bootstrap();

$options = getopt('', ['gabarit::', 'jeton-connecteurs', 'jeton-temporaire', 'dry-run', 'help']);

if (isset($options['help'])) {
    fwrite(STDOUT, "Usage : php eziom/provisioning/provision.php [--gabarit=nom|chemin.json] [--jeton-connecteurs] [--jeton-temporaire] [--dry-run]\n");
    exit(0);
}

$log = static function (string $message): void {
    fwrite(STDOUT, '[eziom-provision] '.$message.PHP_EOL);
};

$fail = static function (string $message): never {
    fwrite(STDERR, '[eziom-provision] ERREUR : '.$message.PHP_EOL);
    exit(1);
};

$env = static function (string $key, ?string $default = null): ?string {
    $value = getenv($key);

    return ($value === false || trim($value) === '') ? $default : trim($value);
};

$dryRun = isset($options['dry-run']);
$email = $env('EZIOM_ADMIN_EMAIL');

if ($email === null || ! filter_var($email, FILTER_VALIDATE_EMAIL)) {
    $fail('EZIOM_ADMIN_EMAIL manquant ou invalide.');
}

$locale = $env('EZIOM_LOCALE', 'fr');
$gabaritName = is_string($options['gabarit'] ?? null) ? $options['gabarit'] : $env('EZIOM_GABARIT', 'standard');
$gabaritPath = str_ends_with($gabaritName, '.json') ? $gabaritName : __DIR__.'/../gabarits/'.$gabaritName.'.json';

if (! is_file($gabaritPath)) {
    $fail("gabarit introuvable : {$gabaritPath}");
}

/** @var array<string, mixed> $gabarit */
$gabarit = json_decode((string) file_get_contents($gabaritPath), true, flags: JSON_THROW_ON_ERROR);
$log("gabarit : {$gabaritPath}".($dryRun ? ' (simulation)' : ''));

// 1. Administrateur --------------------------------------------------------------
$user = User::query()->where('email', $email)->first();

if ($user === null) {
    $password = $env('EZIOM_ADMIN_PASSWORD');
    $generated = $password === null;
    $password ??= Str::password(24);

    if ($dryRun) {
        $log("créerait l'administrateur {$email}");
        exit(0);
    }

    $user = new User;
    $user->forceFill([
        'name' => $env('EZIOM_ADMIN_NAME', Str::title(str_replace(['.', '_', '-'], ' ', Str::before($email, '@')))),
        'email' => $email,
        'password' => $password,
        'locale' => $locale,
        'email_verified_at' => now(),
    ])->save();

    $log("administrateur créé : {$email}");

    if ($generated) {
        // Affiché une seule fois dans les journaux du premier démarrage : à changer dès la première connexion.
        $log("mot de passe généré (à changer à la première connexion) : {$password}");
    }
} else {
    $log("administrateur déjà présent : {$email} (mot de passe inchangé)");

    if ($user->email_verified_at === null && ! $dryRun) {
        $user->forceFill(['email_verified_at' => now()])->save();
        $log('adresse e-mail marquée comme vérifiée');
    }
}

// 2. Espace de travail -----------------------------------------------------------
$workspaceName = $env('EZIOM_WORKSPACE_NAME', (string) ($gabarit['espace']['nom'] ?? 'CRM'));
$workspace = $user->ownedWorkspaces()->oldest()->first();

if ($workspace === null) {
    if ($dryRun) {
        $log("créerait l'espace de travail « {$workspaceName} »");
        exit(0);
    }

    // onlyIfFirst : relancé deux fois, il rend l'espace déjà créé au lieu d'en ouvrir un second.
    $workspace = app(CreateWorkspace::class)->create($user, ['name' => $workspaceName], onlyIfFirst: true);
    $log("espace de travail créé : « {$workspace->name} » ({$workspace->getKey()})");
} else {
    $log("espace de travail déjà présent : « {$workspace->name} » ({$workspace->getKey()})");
}

if ($workspace->onboarding_step !== null && ! $dryRun) {
    // L'instance arrive configurée : on saute l'assistant de démarrage.
    $workspace->forceFill(['onboarding_step' => null])->save();
    $log('assistant de démarrage désactivé pour cet espace');
}

if ((string) $user->current_workspace_id !== (string) $workspace->getKey() && ! $dryRun) {
    $user->switchWorkspace($workspace);
}

$user->refresh();

// 3. Gabarit : étapes du pipeline et attributs personnalisés --------------------
$findField = static fn (string $entity, string $code): ?CustomAttribute => CustomAttribute::query()
    ->withoutGlobalScopes()
    ->where('tenant_id', $workspace->getKey())
    ->where('entity_type', $entity)
    ->where('code', $code)
    ->first();

// Sans espace lié, les options d'attributs ne sont pas lisibles : within() lie l'espace et le tenant.
// Marqueur dans le volume des fichiers (sauvegardé et restauré avec la base) : une fois les étapes posées,
// le client les règle lui-même et le provisioning au démarrage n'y touche plus.
$etapesPosees = storage_path('app/eziom/etapes-pipeline-posees');

resolve(CurrentWorkspace::class)->within($workspace, static function () use ($gabarit, $user, $dryRun, $log, $fail, $findField, $etapesPosees): void {
    $stages = $gabarit['pipeline']['etapes'] ?? [];

    if ($stages !== [] && is_file($etapesPosees)) {
        $log('étapes du pipeline posées le '.trim((string) file_get_contents($etapesPosees)).' : laissées au client');
    } elseif ($stages !== []) {
        $stageField = $findField('opportunity', 'stage') ?? $fail("attribut système 'stage' introuvable sur les opportunités");
        $current = $stageField->options()->withoutGlobalScopes()->orderBy('sort_order')->pluck('name')->all();
        $wanted = array_column($stages, 'nom');

        if ($current === $wanted) {
            $log('étapes du pipeline déjà conformes : '.implode(' → ', $wanted));
        } elseif ($dryRun) {
            $log('remplacerait les étapes '.implode(', ', $current).' par '.implode(', ', $wanted));
        } else {
            $existing = $stageField->options()->withoutGlobalScopes()->get()->keyBy('name');
            $items = [];

            foreach ($stages as $stage) {
                $item = ['name' => $stage['nom']];

                if (isset($stage['couleur'])) {
                    $item['color'] = $stage['couleur'];
                }

                if (isset($stage['celebrer'])) {
                    $item['celebrate'] = (bool) $stage['celebrer'];
                }

                if (isset($stage['categorie'])) {
                    $item['category'] = (OptionCategory::tryFrom((string) $stage['categorie'])
                        ?? $fail("catégorie inconnue pour l'étape {$stage['nom']} : {$stage['categorie']} (unstarted, started, completed, cancelled)"))->value;
                }

                // Une étape existante est réutilisée (par son nom, ou par le nom d'origine qu'elle remplace).
                $source = $existing->get($stage['nom']) ?? (isset($stage['remplace']) ? $existing->get($stage['remplace']) : null);

                if ($source !== null) {
                    $item['current'] = $source->name;
                }

                $items[] = $item;
            }

            // Les étapes retirées n'emportent jamais de fiche : l'action refuse si une opportunité les utilise encore.
            app(SetCustomAttributeOptions::class)->execute(
                $user,
                $stageField,
                CustomAttributeOptionPlan::fromToolInput($stageField, ['options' => $items]),
                capsClears: true,
                keepsColors: true,
            );
            $log('étapes du pipeline : '.implode(' → ', $wanted));
        }

        if (! $dryRun) {
            @mkdir(dirname($etapesPosees), 0775, true);
            file_put_contents($etapesPosees, now()->toDateString().PHP_EOL)
                ?: $fail("marqueur impossible à écrire : {$etapesPosees}");
        }
    }

    foreach ($gabarit['champs'] ?? [] as $champ) {
        $entity = (string) $champ['entite'];
        $code = (string) $champ['code'];

        if ($findField($entity, $code) !== null) {
            $log("attribut déjà présent : {$entity}.{$code}");

            continue;
        }

        if ($dryRun) {
            $log("créerait l'attribut {$entity}.{$code} ({$champ['type']})");

            continue;
        }

        $data = [
            'entity_type' => $entity,
            'type' => $champ['type'],
            'name' => $champ['nom'],
            'code' => $code,
        ];

        if (! empty($champ['unique'])) {
            // Unique par type de fiche : permet aussi l'upsert par l'API (match.field).
            $data['settings'] = ['unique_per_entity_type' => true];
        }

        if (isset($champ['options'])) {
            $data['options'] = array_map(static fn (string $name): array => ['name' => $name], $champ['options']);
        }

        app(CreateCustomAttribute::class)->execute($user, $data);
        $log("attribut créé : {$entity}.{$code} ({$champ['type']})");
    }
});

// 4. Compte technique et jeton pour le service de connecteurs --------------------
if (isset($options['jeton-connecteurs']) && ! $dryRun) {
    $host = parse_url((string) config('app.url'), PHP_URL_HOST) ?: 'localhost';
    $botEmail = $env('EZIOM_CONNECTEURS_EMAIL', "connecteurs@{$host}");
    $bot = User::query()->where('email', $botEmail)->first();

    if ($bot === null) {
        $bot = new User;
        $bot->forceFill([
            'name' => 'Service connecteurs',
            'email' => $botEmail,
            // Personne ne se connecte avec ce compte : un mot de passe aléatoire jamais affiché.
            'password' => Str::password(40),
            'locale' => $locale,
            'email_verified_at' => now(),
        ])->save();
        $log("compte technique créé : {$botEmail}");
    }

    if (! $workspace->users()->whereKey($bot->getKey())->exists() && (string) $workspace->user_id !== (string) $bot->getKey()) {
        // Membre, pas administrateur : il ne peut ni gérer les champs ni les membres.
        $workspace->users()->attach($bot, ['role' => WorkspaceRole::Member->value]);
        $log("compte technique ajouté à l'espace avec le rôle member");
    }

    $abilities = array_values(array_intersect(['read', 'update'], $bot->grantableTokenPermissions((string) $workspace->getKey())));
    $days = (int) $env('EZIOM_CONNECTEURS_JETON_JOURS', '365');

    $token = DB::transaction(function () use ($bot, $workspace, $abilities, $days) {
        $token = $bot->createToken('eziom-connecteurs '.now()->format('Y-m-d'), $abilities);
        $token->accessToken->fill([
            'workspace_id' => $workspace->getKey(),
            'expires_at' => $days > 0 ? now()->addDays($days) : null,
        ])->save();

        return $token;
    });

    // Même format que la page Jetons d'accès : la partie après le « | ».
    $plain = explode('|', $token->plainTextToken, 2)[1];
    $log('jeton connecteurs créé (droits : '.implode(', ', $abilities).", expire dans {$days} j). À copier maintenant dans RELATICLE_API_TOKEN :");
    fwrite(STDOUT, $plain.PHP_EOL);
}

// 5. Jeton d'une heure, tous droits, au nom de l'administrateur : test de fumée et import initial ---
if (isset($options['jeton-temporaire']) && ! $dryRun) {
    $token = $user->createToken('eziom-temporaire '.now()->format('Y-m-d H:i'), ['read', 'create', 'update', 'delete']);
    $token->accessToken->fill(['workspace_id' => $workspace->getKey(), 'expires_at' => now()->addHour()])->save();
    $log('jeton temporaire, tous droits, expire dans 1 h :');
    fwrite(STDOUT, explode('|', $token->plainTextToken, 2)[1].PHP_EOL);
}

$log('terminé');
