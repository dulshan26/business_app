# Techtonic online shop

The Next.js app behind [techtonic.lk](https://techtonic.lk). The
[main README](../README.md) says how to run and publish it.

| Folder | What is in it |
| --- | --- |
| `src/app/` | The pages: home, shop, product, cart, checkout, contact |
| `src/components/` | Parts of pages: header, product card, gallery, visitor counter |
| `src/lib/` | Products from the database, the cart, orders |

Phone numbers, delivery fees and other shop details are in `src/lib/config.ts`.
The delivery fees must match the ones in `functions/web_orders.js`, which works
out what a customer really pays.
