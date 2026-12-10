# Curfox Live International API

The **Curfox Live International API** provides a complete integration layer for merchants to manage logistics operations on the Curfox platform. This collection covers the full order lifecycle — from authentication and reference data retrieval, through order creation, to real-time shipment tracking.

## Getting Started

Before making any API calls, you must generate an authentication token using the **Generate Token** request in the `1) Token` folder. This token is automatically saved to the `auth_secret_18sb` environment variable and is used as a Bearer token for all subsequent requests.

## How to Obtain Your Credentials

Your **Hash Code**, **URL**, and **Tenant** are merchant-specific credentials. Follow these steps to retrieve them:

1. Log in to the **Merchant Portal**
2. Go to **Settings**
3. Select your **Business**
4. Click **Action** → **Third Party Integration**
5. Select a user and submit a request
6. Once the request is **approved by the staff**, your credentials will be visible:
   - **Hash Code** → set as the `hash` environment variable
   - **URL** → set as the `url` environment variable
   - **Tenant** → set as the `tenant` environment variable

## Environment Variables

Set the following variables in your active environment before use:

| Variable | Description |
| :--- | :--- |
| `url` | Base API URL — from Merchant Portal → Third Party Integration |
| `tenant` | Tenant identifier — from Merchant Portal → Third Party Integration |
| `hash` | Merchant integration hash — from Merchant Portal → Third Party Integration |
| `merchant_business_id` | Auto-populated after running **Generate Token** |
| `auth_secret_18sb` | Auto-populated after running **Generate Token** (Bearer token) |

The Flutter app reads the merchant hash from the `CURFOX_HASH` compile-time
environment value. Provide it when running or building the app, for example:

```sh
flutter run --dart-define=CURFOX_HASH="your-merchant-hash"
flutter build web --dart-define=CURFOX_HASH="your-merchant-hash"
```

Do not commit the merchant hash. Compile-time values are included in the
client app, so this does not protect the hash from users of a distributed app;
use a trusted backend to keep the credential private.

## Authentication

All endpoints (except Public Tracking) require **Bearer Token** authentication. The token is obtained via the Generate Token endpoint and stored automatically in the `auth_secret_18sb` environment variable.

## Collection Structure

| Folder | Purpose |
| :--- | :--- |
| `1) Token` | Authenticate and obtain a session token |
| `2) Basic api` | Retrieve reference data (cities, states, settings, order statuses) |
| `3) Order Create` | Create single or bulk shipment orders |
| `4) Tracking` | Track shipments by waybill number (public, no auth required) |
| `5) Merchent Create (Public)` | Public merchant creation endpoints |
| `6) Business Create` | Create business entries |
| `7) Business List` | List business entries |
| `8) Pickup Request` | Manage pickup requests |
| `9) Operation` | Operational endpoints |

---

*Source:* [Curfox Live International API](https://documenter.getpostman.com/view/24983754/2sBYAuRW4N/)
