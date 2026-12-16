// Tests de bout en bout d'une instance Eziom : connexion, pipeline, import CSV.
// Lancement (instance locale démarrée par eziom/tests/instance-locale.sh) :
//   cd eziom/tests/e2e && npm install && npm test
// Variables : E2E_URL (http://localhost:8080), E2E_EMAIL, E2E_MOT_DE_PASSE, E2E_JETON (jeton temporaire de
// provision.php --jeton-temporaire, pour vérifier le résultat par l'API).
// Les tests écrivent des fiches préfixées « E2E » dans l'espace de travail : ne pas les lancer sur un client réel.
import { test, before, after, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { writeFileSync, mkdtempSync, mkdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chromium } from 'playwright';

const URL_BASE = (process.env.E2E_URL ?? 'http://localhost:8080').replace(/\/$/, '');
const EMAIL = process.env.E2E_EMAIL ?? 'admin@exemple.fr';
const MOT_DE_PASSE = process.env.E2E_MOT_DE_PASSE ?? 'MotDePasseDeTest-2026';
const JETON = process.env.E2E_JETON;
const marque = Date.now().toString(36);

let navigateur;
let page;
let espace;

async function api(chemin, options = {}) {
    const reponse = await fetch(`${URL_BASE}/api/v1/${chemin}`, {
        ...options,
        headers: { Authorization: `Bearer ${JETON}`, Accept: 'application/json', 'Content-Type': 'application/json' },
    });
    assert.ok(reponse.ok, `${chemin} : HTTP ${reponse.status}`);
    return reponse.status === 204 ? null : reponse.json();
}

async function attendre(condition, delaiMs = 60000) {
    const fin = Date.now() + delaiMs;
    while (Date.now() < fin) {
        if (await condition()) return;
        await page.waitForTimeout(1000);
    }
    assert.fail('condition non remplie à temps');
}

before(async () => {
    assert.ok(JETON, 'E2E_JETON est requis (provision.php --jeton-temporaire)');
    navigateur = await chromium.launch();
    page = await navigateur.newPage({ viewport: { width: 1600, height: 900 }, locale: 'fr-FR' });
});

afterEach(async (t) => {
    // Capture d'écran de chaque test, gardée dans captures/ pour diagnostiquer un échec.
    mkdirSync('captures', { recursive: true });
    await page?.screenshot({ path: join('captures', `${t.name.replace(/[^a-z0-9]+/gi, '-').slice(0, 60)}.png`) }).catch(() => {});
});

after(async () => {
    await navigateur?.close();
});

test('connexion de l\'administrateur', async () => {
    await page.goto(`${URL_BASE}/app/login`);
    // Le formulaire est protégé par un pot de miel qui rejette une saisie plus rapide qu'un humain.
    await page.waitForTimeout(3500);
    await page.fill('input[type=email]', EMAIL);
    await page.getByRole('button', { name: 'Continuer' }).click();
    await page.locator('input[type=password]').waitFor();
    await page.fill('input[type=password]', MOT_DE_PASSE);
    await page.keyboard.press('Enter');
    await page.waitForURL((u) => /^\/app\/[^/]+$/.test(u.pathname) && !u.pathname.endsWith('/login'));
    espace = new URL(page.url()).pathname.split('/')[2];
    await page.getByRole('link', { name: 'Opportunités' }).first().waitFor();
});

test('pipeline : une opportunité glissée vers « Qualifié » change d\'étape', async () => {
    const nom = `E2E pipeline ${marque}`;
    const champs = await tousLesChamps();
    const etape = champs.find((c) => c.attributes.entity_type === 'opportunity' && c.attributes.code === 'stage');
    const options = Object.fromEntries(etape.attributes.options.map((o) => [o.label, o.value]));
    assert.deepEqual(Object.keys(options), ['Nouveau', 'Qualifié', 'Devis envoyé', 'Gagnée', 'Perdue']);

    const creee = await api('opportunities', { method: 'POST', body: JSON.stringify({ name: nom, custom_attributes: { stage: options['Nouveau'] } }) });
    try {

    await page.goto(`${URL_BASE}/app/${espace}/opportunities`);
    await page.waitForLoadState('networkidle');
    await page.locator('h3.ff-column-title').first().waitFor();
    assert.deepEqual(await page.locator('h3.ff-column-title').allInnerTexts(), Object.keys(options));

    const carte = page.getByText(nom, { exact: true });
    const colonne = page.locator('h3.ff-column-title', { hasText: 'Qualifié' });
    const a = await carte.boundingBox();
    const c = await colonne.boundingBox();
    await page.mouse.move(a.x + 20, a.y + 10);
    await page.mouse.down();
    for (let i = 1; i <= 20; i++) {
        await page.mouse.move(a.x + 20 + ((c.x + 20 - a.x) * i) / 20, a.y + 10 + ((c.y + 80 - a.y) * i) / 20);
    }
    await page.mouse.up();

    await attendre(async () => {
        const lue = await api(`opportunities/${creee.data.id}`);
        return lue.data.attributes.custom_attributes?.stage?.label === 'Qualifié';
    }, 15000);
    } finally {
        await api(`opportunities/${creee.data.id}`, { method: 'DELETE' });
    }
});

test('import CSV d\'entreprises par l\'assistant d\'import', async () => {
    const dossier = mkdtempSync(join(tmpdir(), 'e2e-import-'));
    const fichier = join(dossier, 'entreprises.csv');
    const noms = [`E2E Import A ${marque}`, `E2E Import B ${marque}`];
    writeFileSync(fichier, `Name\n${noms.join('\n')}\n`);

    await page.goto(`${URL_BASE}/app/${espace}/companies/import`);
    await page.waitForLoadState('networkidle');
    await page.locator('input[type=file]').first().setInputFiles(fichier);
    await avancerJusquA("Démarrer l.import", 6);

    // L'import passe par la file « imports » : il vérifie aussi que le worker tourne.
    await attendre(async () => {
        const trouvees = await Promise.all(noms.map((n) => api(`companies?filter[name][$eq]=${encodeURIComponent(n)}`)));
        return trouvees.every((r) => r.data.length === 1);
    }, 90000);

    for (const n of noms) {
        const r = await api(`companies?filter[name][$eq]=${encodeURIComponent(n)}`);
        await api(`companies/${r.data[0].id}`, { method: 'DELETE' });
    }
});

async function tousLesChamps() {
    const champs = [];
    for (let pageNo = 1; ; pageNo++) {
        const r = await api(`custom-attributes?entity_type=opportunity&per_page=100&page=${pageNo}`);
        champs.push(...r.data);
        if (pageNo >= r.meta.last_page) return champs;
    }
}

// Clique sur « Continuer » (puis le bouton final) jusqu'à lancer l'import, en tolérant les étapes intermédiaires.
async function avancerJusquA(libelleFinal, etapesMax) {
    for (let i = 0; i < etapesMax; i++) {
        // Avertissement « Évitez de créer des enregistrements en double » : le test importe des noms uniques.
        const sansAssociation = page.getByRole('button', { name: 'Continuer sans association' });
        if (await sansAssociation.isVisible()) {
            await sansAssociation.click();
            await page.waitForLoadState('networkidle');
            await page.waitForTimeout(1000);
            continue;
        }
        const final = page.getByRole('button', { name: new RegExp(`^\\s*${libelleFinal}`, 'i') });
        if (await final.count() && await final.last().isEnabled()) {
            await page.waitForTimeout(1500);
            await final.last().click();
            await page.waitForLoadState('networkidle');
            // Fenêtre de confirmation « Lancer l'import ».
            await page.getByRole('button', { name: "Lancer l'import" }).click();
            await page.waitForLoadState('networkidle');
            return;
        }
        const suivant = page.getByRole('button', { name: /Continuer/ });
        await suivant.last().waitFor();
        await page.waitForFunction(() => [...document.querySelectorAll('button')].some((b) => /Continuer|Importer/.test(b.innerText) && !b.disabled));
        await suivant.last().click();
        await page.waitForLoadState('networkidle');
        await page.waitForTimeout(1500);
    }
    assert.fail(`bouton « ${libelleFinal} » introuvable`);
}
