/** @type {import('next').NextConfig} */
const nextConfig = {
  cacheComponents: true,
  partialPrefetching: true,
  images: {
    remotePatterns: [
      { protocol: "https", hostname: "firebasestorage.googleapis.com" },
      { protocol: "https", hostname: "storage.googleapis.com" },
    ],
  },
  // Firebase Hosting serves pages that never change as plain files, and those
  // cannot answer the shop's own links: the browser then reloads the whole page.
  // A rule with a condition is one Hosting cannot apply itself, so it leaves
  // these pages to the server, and the links stay instant.
  async headers() {
    return [
      {
        source: "/:page(cart|checkout|contact)/:rest*",
        has: [{ type: "header", key: "rsc" }],
        headers: [{ key: "X-Robots-Tag", value: "noindex" }],
      },
    ];
  },
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
