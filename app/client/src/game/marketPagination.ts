export type MarketPage<T> = {
  items: T[];
  page: number;
  pageCount: number;
  firstResult: number;
  lastResult: number;
  total: number;
};

export function paginateMarketResults<T>(
  items: T[],
  requestedPage: number,
  pageSize = 24,
): MarketPage<T> {
  const safePageSize = Math.max(1, Math.floor(pageSize));
  const pageCount = Math.max(1, Math.ceil(items.length / safePageSize));
  const page = Math.min(pageCount, Math.max(1, Math.floor(requestedPage)));
  const offset = (page - 1) * safePageSize;
  const pageItems = items.slice(offset, offset + safePageSize);

  return {
    items: pageItems,
    page,
    pageCount,
    firstResult: items.length === 0 ? 0 : offset + 1,
    lastResult: offset + pageItems.length,
    total: items.length,
  };
}
