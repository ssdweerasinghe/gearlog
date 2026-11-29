// Loads an owner's-manual PDF into Firestore as searchable text chunks (free: runs on YOUR computer).
// Usage:
//   cd scripts && npm install
//   set GOOGLE_APPLICATION_CREDENTIALS=path\to\serviceAccountKey.json   (Windows: set / PowerShell: $env:...)
//   node ingestManual.mjs <file.pdf> <Make> <Model> <yearFrom> <yearTo> [title]
// Example: node ingestManual.mjs axio.pdf Toyota Axio 2012 2018 "Toyota Axio Owner's Manual"
import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
const pdfParse = createRequire(import.meta.url)("pdf-parse");

const [file, make, model, yf, yt, title = file] = process.argv.slice(2);
if (!file || !make || !model) { console.error("Usage: node ingestManual.mjs <file.pdf> <Make> <Model> <yearFrom> <yearTo> [title]"); process.exit(1); }
initializeApp({ credential: applicationDefault() });
const db = getFirestore();

const pages = [];
await pdfParse(readFileSync(file), { pagerender: async (pg) => { const tc = await pg.getTextContent(); const t = tc.items.map((i) => i.str).join(" "); pages.push(t); return t; } });

const W = 450, O = 60, chunks = [];
pages.forEach((p, i) => {
  const words = p.replace(/\s+/g, " ").trim().split(" ").filter(Boolean);
  for (let s = 0; s < words.length; s += W - O) {
    const slice = words.slice(s, s + W);
    if (slice.length >= 30) chunks.push({ page: i + 1, text: slice.join(" ") });
    if (s + W >= words.length) break;
  }
});

const manualId = `${make}_${model}_${yf}_${yt}`.toLowerCase().replace(/[^a-z0-9_]/g, "");
const old = await db.collection("kb_chunks").where("manualId", "==", manualId).get();
for (const d of old.docs) await d.ref.delete();           // re-running replaces the manual
let batch = db.batch(), n = 0;
for (const c of chunks) {
  batch.set(db.collection("kb_chunks").doc(), { manualId, makeKey: make.toLowerCase(), modelKey: model.toLowerCase(), yearFrom: +yf, yearTo: +yt, title, page: c.page, text: c.text });
  if (++n % 400 === 0) { await batch.commit(); batch = db.batch(); }
}
await batch.commit();
console.log(`Loaded ${chunks.length} chunks from ${pages.length} pages for ${make} ${model}.`);
