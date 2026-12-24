// Shared Firestore schema from the integrated Product, Inventory and Finance modules.
export const financeSchema = {
  events: {collection: "events", fields: ["name", "location", "startDate", "endDate", "status", "closedAt"]},
  summaries: {collection: "financialSummaries", fields: ["salesRevenueCents", "additionalIncomeCents", "operatingExpenseCents", "cogsCents", "receiptCount"]},
  entries: {collection: "entries", fields: ["type", "label", "amountCents", "occurredAt"]},
  products: {collection: "products", fields: ["name", "sellingPriceCents", "recipe", "isActive", "version"]},
  ingredients: {collection: "ingredients", fields: ["name", "unit", "lowStockThreshold", "isActive"]},
  batches: {collection: "stock_batches", fields: ["ingredientId", "remainingQuantity", "remainingCostCents", "receivedAt", "expiryDate", "version"]},
  receipts: {collection: "receipts", fields: ["eventId", "requestId", "soldAt", "status", "items"],
    itemFields: ["productId", "productNameSnapshot", "quantity", "unitSellingPriceCents", "lineCostCents"]},
};

const string = {type: "STRING"};
const pageParameters = {type: "OBJECT", properties: {pageToken: string}};
export const financeTools = [
  {name: "list_events", description: "List events to find names, IDs and dates. Follow nextPageToken when present; a page may not include all events.", parameters: pageParameters},
  {name: "list_financial_summaries", description: "List saved financial summaries with computed amounts in MYR sen. Page totals are not whole-business totals unless complete is true.", parameters: pageParameters},
  {name: "get_financial_summary", description: "Read summaries for 1-10 event IDs and compute combined income, expenses and profit. Missing amounts are unknown, not zero.", parameters: {
    type: "OBJECT", properties: {eventIds: {type: "ARRAY", items: string}}, required: ["eventIds"]}},
  {name: "get_financial_entries", description: "Read additional-income/operating-expense entries for one event. These may already be reflected in its summary; do not add them again.", parameters: {
    type: "OBJECT", properties: {eventId: string, pageToken: string}, required: ["eventId"]}},
  {name: "list_products", description: "Read current product names, prices, recipes and versions. Recipe quantities include their units and amounts. Follow nextPageToken for more products. Missing/empty recipes are reported; current recipes are not historical sales costs.", parameters: pageParameters},
  {name: "list_ingredients", description: "Read ingredient names, IDs, units, active status and low-stock thresholds. Follow nextPageToken for more ingredients. Use returned ingredient IDs with get_inventory_summary.", parameters: pageParameters},
  {name: "get_inventory_summary", description: "Read ingredient and stock-batch records and compute remaining, usable, expired and approaching-expiry quantities and low-stock flags per ingredient. Optional ingredientId; expiringWithinDays defaults to 3 (0-30). Malaysia calendar dates: expiry day remains usable; future-received stock is unavailable. Reads at most 200 ingredients and 200 batches; disclose incomplete data. Quantities must never be added across different units.", parameters: {
    type: "OBJECT", properties: {ingredientId: string, expiringWithinDays: {type: "INTEGER", minimum: 0, maximum: 30}}}},
  {name: "get_sales_summary", description: "Compute sales revenue, COGS, gross profit and product quantities directly from Tang's receipts, excluding voided receipts. Optional eventId/productId and inclusive YYYY-MM-DD dates in Malaysia time. Reads up to 200 recent receipts; incomplete results must not be presented as full totals. Gross profit excludes operating expenses and additional income.", parameters: {
    type: "OBJECT", properties: {eventId: string, productId: string, startDate: string, endDate: string}}},
];

type Data = Record<string, unknown>;
type Value = {stringValue?: string; integerValue?: string; doubleValue?: number; timestampValue?: string; booleanValue?: boolean;
  arrayValue?: {values?: Value[]}; mapValue?: {fields?: Record<string, Value>}};
type Document = {name: string; fields?: Record<string, Value>};
export class DataAccessError extends Error {
  constructor(readonly status: number, message: string) {super(message);}
}

function decode(document: Document, fields: string[]): Data {
  const record: Data = {eventId: document.name.split("/").at(-1)};
  for (const field of fields) {
    const value = document.fields?.[field];
    if (value?.integerValue !== undefined) {
      const number = Number(value.integerValue);
      record[field] = Number.isSafeInteger(number) ? number : null;
    } else {
      const scalar = value?.stringValue ?? value?.timestampValue ?? value?.doubleValue ?? value?.booleanValue ?? null;
      record[field] = typeof scalar === "string" ? scalar.slice(0, 500) : scalar;
    }
  }
  return record;
}

type Quantity = {milliUnits: number; amount: number; unit: string};
function quantity(value?: Value): Quantity | null {
  const fields = value?.mapValue?.fields;
  const raw = fields?.milliUnits?.integerValue ?? fields?.milliUnits?.doubleValue;
  const unit = fields?.unit?.stringValue;
  const milliUnits = raw === undefined ? NaN : Number(raw);
  if (!Number.isSafeInteger(milliUnits) || milliUnits < 0 || !["g", "ml", "pcs"].includes(unit || "")) return null;
  return {milliUnits, amount: milliUnits / 1000, unit: unit!};
}

function productRecord(document: Document): Data {
  const {eventId: productId, ...fields} = decode(document, financeSchema.products.fields);
  const savedRecipe = document.fields?.recipe?.arrayValue;
  const recipe = savedRecipe ? (savedRecipe.values || []).map(item => {
    const id = item.mapValue?.fields?.ingredientId?.stringValue;
    return {ingredientId: id && /^[A-Za-z0-9_-]{1,128}$/.test(id) ? id : null,
      quantityPerProduct: quantity(item.mapValue?.fields?.quantityPerProduct)};
  }) : null;
  const recipeComplete = Boolean(recipe?.length && recipe.every(item =>
    item.ingredientId && /^[A-Za-z0-9_-]{1,128}$/.test(item.ingredientId) &&
    item.quantityPerProduct && item.quantityPerProduct.milliUnits > 0) &&
    new Set(recipe.map(item => item.ingredientId)).size === recipe.length);
  return {productId, ...fields, recipe, recipeComplete,
    issues: recipeComplete ? [] : ["The product recipe is missing, empty or invalid; it must be completed before selling."]};
}

function ingredientRecord(document: Document): Data {
  const {eventId: ingredientId, ...fields} = decode(document, financeSchema.ingredients.fields);
  return {ingredientId, ...fields, lowStockThreshold: quantity(document.fields?.lowStockThreshold)};
}

function stockTime(value: unknown): number | null {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}/.test(value)) return null;
  try {dateBoundary(value.slice(0, 10));} catch {return null;}
  const withTime = value.length === 10 ? `${value}T00:00:00` : value;
  const time = Date.parse(/(Z|[+-]\d{2}:\d{2})$/i.test(withTime) ? withTime : `${withTime}+08:00`);
  return Number.isFinite(time) ? time : null;
}

function inventoryRecords(ingredients: Document[], batches: Document[], now: number,
  days: number, batchesComplete: boolean): Data[] {
  const day = (time: number) => Math.floor((time + 8 * 3600000) / 86400000);
  return ingredients.map(document => {
    const ingredient = ingredientRecord(document);
    const unit = ingredient.unit as string;
    const issues = new Set<string>();
    let total = 0, usable = 0, expired = 0, expiring = 0, future = 0;
    let cost: number | null = 0;
    let quantitiesKnown = ["g", "ml", "pcs"].includes(unit), datesKnown = true;
    if (!quantitiesKnown) issues.add("Ingredient unit is missing or invalid.");
    const records = batches.filter(batch => batch.fields?.ingredientId?.stringValue === ingredient.ingredientId).map(batch => {
      const {eventId: batchId, ...fields} = decode(batch, financeSchema.batches.fields);
      const remaining = quantity(batch.fields?.remainingQuantity);
      const received = stockTime(fields.receivedAt), expiry = stockTime(fields.expiryDate);
      let status = "unknown";
      if (!remaining || remaining.unit !== unit) {
        quantitiesKnown = false;
        issues.add("Some batch quantities are missing, invalid or use a different unit.");
        cost = null;
      } else {
        total += remaining.milliUnits;
        if (remaining.milliUnits === 0) status = "empty";
        else {
          if (!Number.isSafeInteger(fields.remainingCostCents) || Number(fields.remainingCostCents) < 0) {
            cost = null;
            issues.add("Some remaining batch costs are unknown.");
          } else if (cost !== null) cost += Number(fields.remainingCostCents);
          if (received === null || expiry === null) {
            datesKnown = false;
            issues.add("Some batch dates are missing or invalid; usable and expiry totals are unknown.");
          } else if (received > now) {
            future += remaining.milliUnits;
            status = "not_received";
          } else if (day(expiry) < day(now)) {
            expired += remaining.milliUnits;
            status = "expired";
          } else {
            usable += remaining.milliUnits;
            status = day(expiry) <= day(now) + days ? "expiring" : "available";
            if (status === "expiring") expiring += remaining.milliUnits;
          }
        }
      }
      return {batchId, ...fields, remainingQuantity: remaining, status};
    });
    if (![total, usable, expired, expiring, future].every(Number.isSafeInteger)) {
      quantitiesKnown = false;
      issues.add("Inventory quantities exceed supported precision.");
    }
    if (cost !== null && !Number.isSafeInteger(cost)) {
      cost = null;
      issues.add("Inventory cost exceeds supported precision.");
    }
    const asQuantity = (value: number, known: boolean) => known ? {milliUnits: value, amount: value / 1000, unit} : null;
    const threshold = ingredient.lowStockThreshold as Quantity | null;
    if (threshold && threshold.unit !== unit) issues.add("Low-stock threshold uses a different unit.");
    return {...ingredient,
      totalQuantity: asQuantity(total, quantitiesKnown),
      usableQuantity: asQuantity(usable, quantitiesKnown && datesKnown),
      expiredQuantity: asQuantity(expired, quantitiesKnown && datesKnown),
      expiringQuantity: asQuantity(expiring, quantitiesKnown && datesKnown),
      futureReceivedQuantity: asQuantity(future, quantitiesKnown && datesKnown),
      remainingCostCents: cost,
      isLowStock: threshold && threshold.unit === unit && quantitiesKnown && datesKnown && batchesComplete
        ? usable <= threshold.milliUnits : null,
      batches: records, issues: [...issues]};
  });
}

function totals(record: Data): Data {
  const missingFields = financeSchema.summaries.fields.slice(0, 4).filter(field => !Number.isSafeInteger(record[field]));
  if (missingFields.length) return {...record, missingFields, totalIncomeCents: null, totalExpenseCents: null, profitCents: null};
  const income = Number(record.salesRevenueCents) + Number(record.additionalIncomeCents);
  const expenses = Number(record.operatingExpenseCents) + Number(record.cogsCents);
  if (![income, expenses, income - expenses].every(Number.isSafeInteger)) {
    return {...record, totalIncomeCents: null, totalExpenseCents: null, profitCents: null, error: "Amounts exceed supported precision."};
  }
  return {...record, totalIncomeCents: income, totalExpenseCents: expenses, profitCents: income - expenses};
}

function combined(records: Data[]): Data | null {
  const fields = ["totalIncomeCents", "totalExpenseCents", "profitCents"];
  if (!records.length || records.some(record => fields.some(field => !Number.isSafeInteger(record[field])))) return null;
  const result = Object.fromEntries(fields.map(field => [field, records.reduce((sum, record) => sum + Number(record[field]), 0)]));
  return Object.values(result).every(Number.isSafeInteger) ? result : null;
}

function dateBoundary(value: unknown): number | undefined {
  if (value === undefined) return undefined;
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new DataAccessError(400, "Use YYYY-MM-DD dates.");
  const time = Date.parse(`${value}T00:00:00+08:00`);
  if (!Number.isFinite(time) || new Date(time + 8 * 3600000).toISOString().slice(0, 10) !== value) {
    throw new DataAccessError(400, "Invalid calendar date.");
  }
  return time;
}

function summarizeSales(documents: Document[], args: Data, start?: number, end?: number): Data {
  let receiptCount = 0, quantitySold = 0, revenueCents = 0;
  let cogsCents: number | null = 0;
  const products = new Map<string, {productId: string; productName: string; quantitySold: number; revenueCents: number; cogsCents: number | null}>();
  const issues = new Set<string>();
  const requests = new Set<string>();
  for (const document of documents) {
    const receipt = decode(document, financeSchema.receipts.fields);
    const status = typeof receipt.status === "string" ? receipt.status.toLowerCase() : "";
    if (status === "voided") continue;
    if (args.eventId && receipt.eventId !== args.eventId) continue;
    const time = typeof receipt.soldAt === "string" ? Date.parse(receipt.soldAt) : NaN;
    if (!Number.isFinite(time) || status !== "active") {
      issues.add("Some receipts have an invalid date or status and were not counted.");
      continue;
    }
    if ((start !== undefined && time < start) || (end !== undefined && time >= end + 86400000)) continue;
    const items = document.fields?.items?.arrayValue?.values;
    if (!items?.length) {
      issues.add("Some active receipts have no readable line items and were not counted.");
      continue;
    }
    const lines = items.map(item => decode({name: "", fields: item.mapValue?.fields}, financeSchema.receipts.itemFields));
    const selected = args.productId ? lines.filter(item => item.productId === args.productId) : lines;
    if (!selected.length) continue;
    if (selected.some(item => typeof item.productId !== "string" || !item.productId ||
        !Number.isSafeInteger(item.quantity) || Number(item.quantity) <= 0 ||
        !Number.isSafeInteger(item.unitSellingPriceCents) || Number(item.unitSellingPriceCents) < 0 ||
        !Number.isSafeInteger(Number(item.quantity) * Number(item.unitSellingPriceCents)))) {
      issues.add("Some active receipts contain invalid quantities/prices and were not counted.");
      continue;
    }
    if (typeof receipt.requestId === "string" && receipt.requestId) {
      if (requests.has(receipt.requestId)) issues.add("Repeated request IDs were found. Figures reflect saved receipts and may include duplicate sales.");
      requests.add(receipt.requestId);
    }
    receiptCount++;
    for (const line of selected) {
      const quantity = Number(line.quantity);
      const revenue = quantity * Number(line.unitSellingPriceCents);
      // Tang stores the TOTAL line cost, not the unit cost. Do not multiply it again.
      const cost = Number.isSafeInteger(line.lineCostCents) && Number(line.lineCostCents) >= 0 ? Number(line.lineCostCents) : null;
      const id = line.productId as string;
      const product = products.get(id) || {productId: id,
        productName: typeof line.productNameSnapshot === "string" ? line.productNameSnapshot : id,
        quantitySold: 0, revenueCents: 0, cogsCents: 0};
      product.quantitySold += quantity;
      product.revenueCents += revenue;
      product.cogsCents = product.cogsCents === null || cost === null ? null : product.cogsCents + cost;
      products.set(id, product);
      quantitySold += quantity;
      revenueCents += revenue;
      cogsCents = cogsCents === null || cost === null ? null : cogsCents + cost;
      if (cost === null) issues.add("Some line costs are missing or invalid; COGS and gross profit are unknown.");
    }
  }
  if (![quantitySold, revenueCents, ...(cogsCents === null ? [] : [cogsCents])].every(Number.isSafeInteger)) {
    throw new DataAccessError(400, "Sales amounts exceed supported precision.");
  }
  const productSales = [...products.values()].sort((a, b) => b.quantitySold - a.quantitySold);
  return {receiptCount, quantitySold, revenueCents, cogsCents,
    grossProfitCents: cogsCents === null ? null : revenueCents - cogsCents,
    productSales: productSales.slice(0, 20), productCount: productSales.length,
    issues: [...issues], complete: issues.size === 0};
}

export function createFinanceReader(token: string, signal: AbortSignal) {
  const sources = new Set<string>();
  const base = "https://firestore.googleapis.com/v1/projects/hollybiz-43e61/databases/(default)/documents/";
  let reads = 0;
  async function read(path: string, fields: string[], list = false, pageToken?: unknown, orderBy?: string) {
    if (++reads > 40) throw new DataAccessError(429, "Too many database reads. Ask about fewer events.");
    const url = new URL(base + path.split("/").map(encodeURIComponent).join("/"));
    for (const field of fields) url.searchParams.append("mask.fieldPaths", field);
    if (list) {
      url.searchParams.set("pageSize", "25");
      if (orderBy) url.searchParams.set("orderBy", orderBy);
      if (pageToken !== undefined) {
        if (typeof pageToken !== "string" || pageToken.length > 4096) throw new DataAccessError(400, "Invalid page token.");
        url.searchParams.set("pageToken", pageToken);
      }
    }
    // User ID token, not Admin credentials: existing Firestore Rules still apply.
    const response = await fetch(url, {method: "GET", headers: {Authorization: `Bearer ${token}`}, signal});
    if (response.status === 401) throw new DataAccessError(401, "Your login expired. Please sign in again.");
    if (response.status === 403) throw new DataAccessError(403, "Your account is not allowed to read the requested financial data under Firestore Rules.");
    if (response.status === 404) return null;
    if (!response.ok) throw new DataAccessError(502, "Firestore could not be read. Please try again later.");
    sources.add(path);
    return await response.json() as {documents?: Document[]; nextPageToken?: string} & Document;
  }
  function eventId(value: unknown): string {
    if (typeof value !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(value)) throw new DataAccessError(400, "Invalid record ID.");
    return value;
  }
  async function scan(schema: {collection: string; fields: string[]}) {
    const documents: Document[] = [];
    let pageToken: string | undefined;
    for (let page = 0; page < 8; page++) {
      const result = await read(schema.collection, schema.fields, true, pageToken);
      documents.push(...(result?.documents || []));
      pageToken = result?.nextPageToken;
      if (!pageToken) break;
    }
    return {documents, complete: !pageToken};
  }
  async function run(name: string, args: Data): Promise<Data> {
    if (name === "list_products") {
      const schema = financeSchema.products;
      const result = await read(schema.collection, schema.fields, true, args.pageToken);
      const records = (result?.documents || []).map(productRecord);
      return {records, complete: !result?.nextPageToken, nextPageToken: result?.nextPageToken || null};
    }
    if (name === "list_ingredients") {
      const schema = financeSchema.ingredients;
      const result = await read(schema.collection, schema.fields, true, args.pageToken);
      const records = (result?.documents || []).map(ingredientRecord);
      return {records, complete: !result?.nextPageToken, nextPageToken: result?.nextPageToken || null};
    }
    if (name === "get_inventory_summary") {
      const id = args.ingredientId === undefined ? undefined : eventId(args.ingredientId);
      const days = args.expiringWithinDays ?? 3;
      if (!Number.isInteger(days) || Number(days) < 0 || Number(days) > 30) {
        throw new DataAccessError(400, "Choose an expiry window from 0 to 30 days.");
      }
      const [ingredients, batches] = await Promise.all([scan(financeSchema.ingredients), scan(financeSchema.batches)]);
      const now = Date.now();
      const selected = id ? ingredients.documents.filter(doc => doc.name.split("/").at(-1) === id) : ingredients.documents;
      const records = inventoryRecords(selected, batches.documents, now, Number(days), batches.complete);
      const ids = new Set(ingredients.documents.map(doc => doc.name.split("/").at(-1)));
      const unmatchedBatchIds = batches.documents.filter(doc => !ids.has(doc.fields?.ingredientId?.stringValue))
        .map(doc => doc.name.split("/").at(-1));
      const complete = ingredients.complete && batches.complete && !unmatchedBatchIds.length &&
        records.every(record => !(record.issues as string[]).length);
      return {records, asOf: new Date(now).toISOString(), timeZone: "Asia/Kuala_Lumpur", expiringWithinDays: days,
        expiryRule: "Expiry day remains usable; future-received stock is excluded from usable quantities.",
        scannedIngredients: ingredients.documents.length, scannedBatches: batches.documents.length,
        unmatchedBatchIds, complete, truncated: !ingredients.complete || !batches.complete,
        warning: !ingredients.complete || !batches.complete ? "Only up to 200 ingredients and 200 batches were scanned. Quantities are partial; low-stock flags may be unknown." :
          unmatchedBatchIds.length ? "Some batches reference ingredients not found in the scanned ingredient list." : null};
    }
    if (name === "get_sales_summary") {
      if (args.eventId !== undefined) eventId(args.eventId);
      if (args.productId !== undefined) eventId(args.productId);
      const start = dateBoundary(args.startDate), end = dateBoundary(args.endDate);
      if (start !== undefined && end !== undefined && end < start) throw new DataAccessError(400, "End date cannot be before start date.");
      const documents: Document[] = [];
      let pageToken: string | undefined;
      for (let page = 0; page < 8; page++) {
        const result = await read(financeSchema.receipts.collection, financeSchema.receipts.fields, true, pageToken, "soldAt desc");
        documents.push(...(result?.documents || []));
        pageToken = result?.nextPageToken;
        if (!pageToken) break;
      }
      const summary = summarizeSales(documents, args, start, end);
      return {...summary, filters: args, scannedReceipts: documents.length,
        complete: summary.complete && !pageToken, truncated: Boolean(pageToken),
        warning: pageToken ? "Only the 200 most recent receipts were scanned. These are partial results." : null};
    }
    if (name === "list_events" || name === "list_financial_summaries") {
      const schema = name === "list_events" ? financeSchema.events : financeSchema.summaries;
      const result = await read(schema.collection, schema.fields, true, args.pageToken);
      const records = (result?.documents || []).map(document => {
        const data = decode(document, schema.fields);
        return name === "list_events" ? data : totals(data);
      });
      return {records, complete: !result?.nextPageToken, nextPageToken: result?.nextPageToken || null,
        ...(name === "list_financial_summaries" ? {pageTotals: combined(records)} : {})};
    }
    if (name === "get_financial_summary") {
      if (!Array.isArray(args.eventIds) || args.eventIds.length < 1 || args.eventIds.length > 10) throw new DataAccessError(400, "Choose 1-10 event IDs.");
      const records: Data[] = [];
      for (const id of [...new Set(args.eventIds.map(eventId))]) {
        const result = await read(`${financeSchema.summaries.collection}/${id}`, financeSchema.summaries.fields);
        records.push(result ? totals(decode(result, financeSchema.summaries.fields)) :
          {eventId: id, error: "No saved financial summary exists for this event."});
      }
      return {records, combinedTotals: combined(records), complete: records.every(record => !record.error && !record.missingFields)};
    }
    if (name === "get_financial_entries") {
      const id = eventId(args.eventId);
      const result = await read(`${financeSchema.events.collection}/${id}/${financeSchema.entries.collection}`, financeSchema.entries.fields, true, args.pageToken);
      const records = (result?.documents || []).map(document => {
        const data = decode(document, financeSchema.entries.fields);
        return {...data, id: data.eventId, eventId: id};
      });
      return {records, complete: !result?.nextPageToken, nextPageToken: result?.nextPageToken || null};
    }
    throw new DataAccessError(400, "This data tool is not supported.");
  }
  return {run, sources};
}
