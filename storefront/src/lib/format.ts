export function formatLKR(value: number) {
  return `Rs. ${Math.round(value).toLocaleString("en-LK")}`;
}
