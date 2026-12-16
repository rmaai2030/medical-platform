import '@fontsource-variable/cairo';
import './styles.css';
import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import App from './App';
import { makeScanPlaceholder, reportFromRows } from './ai';
import { Store } from './store';
import { StoreCtx, toThumbnail } from './ui';

const store = new Store(true);

/** Demo only: draws the illustrative report and scan images for seeded results. */
async function ensureDemoImages() {
  for (const o of store.state.orders.filter((x) => x.demoImages)) {
    const p = store.patient(o.patientId);
    const when = o.resultAt ?? o.createdAt;
    const blobs =
      o.type === 'lab' && o.rows
        ? [await reportFromRows(p.name, store.facility(o.facilityId).name, o.rows, when)]
        : [
            await makeScanPlaceholder(p.name, 'LIVER – RT LOBE', 7, when),
            await makeScanPlaceholder(p.name, 'RT KIDNEY – LONG', 19, when),
            await makeScanPlaceholder(p.name, 'GALLBLADDER', 31, when),
          ];
    const images: string[] = [];
    for (const b of blobs) images.push(await toThumbnail(b, 1200));
    store.attachDemoImages(o.id, images);
  }
}

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <StoreCtx.Provider value={store}>
      <App />
    </StoreCtx.Provider>
  </StrictMode>,
);

ensureDemoImages().catch(() => {
  // Pictures are a demo extra; the dashboard works without them.
});
