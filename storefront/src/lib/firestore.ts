import { FIREBASE } from "./config";

type FsValue = Record<string, unknown>;

const BASE = `https://firestore.googleapis.com/v1/projects/${FIREBASE.projectId}/databases/(default)/documents`;

function decode(value: FsValue): unknown {
  if ("stringValue" in value) return value.stringValue;
  if ("integerValue" in value) return Number(value.integerValue);
  if ("doubleValue" in value) return Number(value.doubleValue);
  if ("booleanValue" in value) return value.booleanValue;
  if ("nullValue" in value) return null;
  if ("timestampValue" in value) return Date.parse(String(value.timestampValue));
  if ("arrayValue" in value) {
    const values = (value.arrayValue as { values?: FsValue[] }).values ?? [];
    return values.map(decode);
  }
  if ("mapValue" in value) {
    const fields = (value.mapValue as { fields?: Record<string, FsValue> }).fields ?? {};
    return decodeFields(fields);
  }
  return null;
}

function decodeFields(fields: Record<string, FsValue>) {
  const out: Record<string, unknown> = {};
  for (const [key, val] of Object.entries(fields)) out[key] = decode(val);
  return out;
}

export type RawDoc = { id: string; data: Record<string, unknown> };

type RestDoc = { name: string; fields?: Record<string, FsValue> };

function toDoc(doc: RestDoc): RawDoc {
  return {
    id: doc.name.split("/").pop() ?? "",
    data: decodeFields(doc.fields ?? {}),
  };
}

export async function listDocs(collection: string): Promise<RawDoc[]> {
  const docs: RawDoc[] = [];
  let pageToken = "";
  do {
    const url = `${BASE}/${collection}?pageSize=300&key=${FIREBASE.apiKey}${
      pageToken ? `&pageToken=${encodeURIComponent(pageToken)}` : ""
    }`;
    const res = await fetch(url);
    if (!res.ok) throw new Error(`Firestore list ${collection}: ${res.status}`);
    const json = (await res.json()) as {
      documents?: RestDoc[];
      nextPageToken?: string;
    };
    docs.push(...(json.documents ?? []).map(toDoc));
    pageToken = json.nextPageToken ?? "";
  } while (pageToken);
  return docs;
}

export async function getDoc(collection: string, id: string): Promise<RawDoc | null> {
  const res = await fetch(
    `${BASE}/${collection}/${encodeURIComponent(id)}?key=${FIREBASE.apiKey}`,
  );
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`Firestore get ${collection}/${id}: ${res.status}`);
  return toDoc((await res.json()) as RestDoc);
}
