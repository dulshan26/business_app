# techtonic.lk shop (React)

Customer web shop for techtonic.lk. A standalone Vite + React + TypeScript project that
uses the **same Firebase project as the Flutter admin app** (`retail-e879d`, Firestore in
`asia-south1`). It has its own `package.json` and its own `firebase.json`, so it can be
moved to its own Git repository at any time.

| What | Where it lives | Who owns it |
| --- | --- | --- |
| Shop UI (this folder) | `shop/` → Firebase Hosting site `shop` | this project |
| Order function `placeWebOrder` | `../functions/index.js` | Flutter repo |
| Firestore rules | `../firestore.rules` | Flutter repo |
| Admin app (Flutter web) | `../build/web` → default Hosting site | Flutter repo |

## How it talks to Firebase

- **Reads (read-only):** product list and product pages read the `stock` collection
  (the same collection the Flutter shop lists), plus `banners/hero_banner`.
  Change the collection with `VITE_CATALOG_COLLECTION` if you move the catalogue to `products`.
- **Orders:** checkout calls the callable Cloud Function `placeWebOrder`
  (region `asia-south1`). The browser never writes to Firestore. The function, in one
  transaction, re-reads prices and stock, rejects the order if anything is out of stock,
  takes the stock down, writes `stock/{id}/transactions`, creates the `sales_new` order
  (`status: "Web Sales"`, `courierStatus: "Pending"`, `smsSent: false`), adds to
  `sales_summary/overall`, and creates/updates the customer in `customers` by phone.
- **Cart:** kept in the browser (`localStorage`). Prices in the cart are for display; the
  server's price is what gets charged. Delivery is a flat LKR 400 (same as the Flutter shop).

## Screens

| Route | Page |
| --- | --- |
| `/` | Home: hero banner, search, categories, latest products |
| `/product/:id` | Product: images, option selection, price and stock per option |
| `/cart` | Cart |
| `/checkout` | Name, phone, second phone, address → `placeWebOrder` |
| `/order/:id` | Order placed |

Code layout: `src/data/` (Firebase, typed models, catalogue reads, order call),
`src/cart/` (cart state), `src/pages/`, `src/components/`.

## Run locally

```bash
cd shop
cp .env.example .env.local   # then fill in the values (see lib/firebase/firebase_options.dart, web)
npm install
npm run dev                  # http://localhost:5173
```

Other scripts: `npm run build` (output in `dist/`), `npm run lint`, `npm run preview`.

> Until the new Firestore rules are deployed, the live database only allows signed-in
> reads, so the shop will show "Couldn't load this page". To try everything locally
> first, use the emulators (below).

### Try it against the emulators (nothing touches live data)

Needs Java 21+ (`brew install openjdk@21`) and `npm install` in `functions/` once.
From the repo root:

```bash
JAVA_HOME=/opt/homebrew/opt/openjdk@21 firebase emulators:start --only firestore,functions --project demo-retail
```

Automated order tests (seeds test stock in the emulator, 36 checks: pricing, stock,
oversell, bad input, legacy options, two buyers racing for the last unit):

```bash
node functions/test/placeWebOrder.emulator.js
```

To click through the shop against the same emulator data:

```bash
cd shop && VITE_USE_EMULATORS=true VITE_FIREBASE_PROJECT_ID=demo-retail npm run dev
```

## Deploy (run these yourself; nothing has been deployed)

### 1. Rules and the order function (from the repo root)

```bash
firebase deploy --only firestore:rules
```

```bash
firebase deploy --only functions:placeWebOrder
```

### 2. Create the shop's Hosting site (one time)

Pick a site name, e.g. `techtonic-shop` (it becomes `techtonic-shop.web.app`):

```bash
firebase hosting:sites:create techtonic-shop
```

Link it to the `shop` target, from inside `shop/`:

```bash
cd shop && firebase target:apply hosting shop techtonic-shop
```

### 3. Deploy the shop (from `shop/`)

```bash
npm run build && firebase deploy --only hosting:shop
```

### Admin app stays where it is

The root `firebase.json` still deploys the Flutter build (`build/web`) to the project's
default Hosting site, so `firebase deploy --only hosting` from the repo root is unchanged.
If you'd rather name the admin site too, add `"target": "admin"` to the root hosting block
and run, from the repo root:

```bash
firebase target:apply hosting admin retail-e879d
```

### Custom domain

In the Firebase console → Hosting → the `techtonic-shop` site → **Add custom domain**
(`techtonic.lk` and `www.techtonic.lk`), then add the DNS records it shows at your
domain registrar.
