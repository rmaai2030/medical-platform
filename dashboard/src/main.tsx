import '@fontsource-variable/cairo';
import './styles.css';
import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import App from './App';
import { Store } from './store';
import { StoreCtx } from './ui';

const store = new Store(true);

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <StoreCtx.Provider value={store}>
      <App />
    </StoreCtx.Provider>
  </StrictMode>,
);
