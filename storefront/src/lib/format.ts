export function formatLKR(value: number) {
  return `Rs. ${Math.round(value).toLocaleString("en-LK")}`;
}

/** "Tuya WiFi Camera 4MP, Night Vision, ..." -> a short title and its details. */
export function splitName(name: string) {
  const at = name.indexOf(", ");
  return at < 12
    ? { title: name, detail: "" }
    : { title: name.slice(0, at), detail: name.slice(at + 2) };
}
