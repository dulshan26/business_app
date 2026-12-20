# Techtonic

The software behind [techtonic.lk](https://techtonic.lk): the online shop, the
app the staff work in, and the server code that connects them to the courier,
SMS and card payments.

| Folder | What it is | Where it runs |
| --- | --- | --- |
| `lib/` | **Admin app** (Flutter): sales, stock, customers, courier, visitors | [retail-e879d-admin.web.app](https://retail-e879d-admin.web.app) |
| `storefront/` | **Online shop** (Next.js) | [techtonic.lk](https://techtonic.lk) |
| `functions/` | **Server code** (Firebase Functions) | Firebase, `asia-south1` |
| `firestore.rules` | Who may read and change the data | Firebase |
| `docs/` | Guide to the courier's API | |

## Admin app

```
lib/
  main.dart      starts Firebase, then the app
  app/           the app, the sign-in gate, the data every page shares
  core/          what all features use: saving, messages, colours, loaders
  features/      one folder per job
    auth/        sign-in
    dashboard/   first page and totals
    sales/       a new sale: customer, items, save
    orders/      order list, editing, statuses, invoice PDF
    courier/     booking with Royal Express (Curfox)
    stock/       items, stock in and out, history
    customers/   customer list and form
    visitors/    website visitors
    banner/      the banner of the online shop
  unused/        old code that nothing uses
test/            tests, in the same folders
```

The end of a file name says what it does: `_page` is a screen, `_controller`
keeps the live data for the screens, `_service` reads and writes the database.

Rules that keep it fast and safe:

- **Every write goes through `save()`** in `lib/core/save.dart`. It stores
  everything or nothing, and says so when it cannot. A plain Firestore `set` or
  `update` waits for ever when the connection drops, and the page looks stuck.
- **Make the ID of a new record before the first try**, so pressing Save again
  can never store it twice.
- **Stock changes together with its log entry**, in the same `save()`. Only
  `order_service.dart` and `stock_service.dart` change it.
- **Read live data from a `LiveController`.** Never start a query inside
  `build`: it starts again on every redraw, and the page flickers.
- **Open a page with its own `open()`**, which gives it its address and the
  page transition.

## Run it

You need Flutter 3.44, Node 24, the Firebase CLI and, for the emulators,
Java 21.

```bash
flutter pub get
npm --prefix functions install
npm --prefix storefront install
```

| | |
| --- | --- |
| Admin app | `flutter run -d chrome` |
| Online shop | `npm --prefix storefront run dev`, then open http://localhost:3000 |

Both use the **real** shop. A sale saved in the admin app changes real stock and
sends a real SMS, so try things on made-up data.

### Try it on made-up data

Start a database that exists only on your computer:

```bash
firebase emulators:start --only auth,firestore --project demo-retail
```

Then, in a second terminal, fill it and start the app:

```bash
node functions/test/seed.emulator.js
flutter run -d chrome --dart-define=USE_EMULATORS=true
```

Sign in with the account near the top of `functions/test/seed.emulator.js`.
Photos and courier booking do not work there.

## Test it

```bash
flutter analyze && flutter test
npm --prefix storefront run lint
firebase emulators:exec --only firestore --project demo-retail \
  "node functions/test/backend.emulator.js && node functions/test/web_orders.emulator.js && node functions/test/visits.emulator.js"
```

## Publish it

| | |
| --- | --- |
| Admin app | `flutter build web --release && firebase deploy --only hosting` |
| Online shop | `cd storefront && firebase deploy --only hosting` |
| One function | `firebase deploy --only functions:recordVisit` |
| Access rules | `firebase deploy --only firestore:rules` |

- Publish functions by name. A plain `firebase deploy` would also publish the
  ones that are not ready.
- The shop does not offer card payment yet. When PayHere is ready, set its
  Merchant ID and secret (below), publish `placeWebOrder`, `webOrderStatus` and
  `payhereNotify`, then set `cardPayments` to `true` in
  `storefront/src/lib/config.ts`.

## Server code

| File in `functions/` | What it does |
| --- | --- |
| `curfox.js` | Books orders with the courier and updates their status |
| `sms.js` | Texts customers about new orders and status changes |
| `web_orders.js` | Takes orders from the online shop, and card payments (PayHere) |
| `visits.js` | Counts website visitors |
| `sheets_sync.js` | Copies sales and stock to the Google Sheet |
| `shop.js` | What the functions called by the online shop share |

Secrets are kept by Firebase, never in this repository: `CURFOX_HASH`,
`TEXTLK_API_KEY` and `PAYHERE_MERCHANT_SECRET`. Set one with
`firebase functions:secrets:set NAME`. Two settings that are not secret go in
`functions/.env`: `PAYHERE_MERCHANT_ID`, and `PAYHERE_MODE` (`sandbox` or
`live`).

## Data

| Firestore collection | What is in it |
| --- | --- |
| `sales_new` | Every order |
| `stock` | The items for sale. `stock/{item}/transactions` logs every stock move |
| `customers` | Customers added in the admin app |
| `staff` | Who may use the admin app: one document per person, named after their user ID. Add people in the Firebase console |
| `banners` | The banner of the online shop |
| `site_stats` | Website visitors, one document per day |
| `web_orders` | Orders placed in the online shop, with their payment |

`sales_summary` is left over from an older version. The app now adds up the
orders themselves.
