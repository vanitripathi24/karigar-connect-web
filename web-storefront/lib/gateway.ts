// Gateway is on 8010, not the build plan's 8000 — see infra/docker-compose.yml
// (8000 is already used by an unrelated local process on this dev machine).
export const GATEWAY_URL = process.env.GATEWAY_URL || "http://localhost:8010";

export type Product = {
  id: string;
  title_en: string | null;
  title_hi: string | null;
  description_en: string | null;
  description_hi: string | null;
  raw_photo_url: string | null;
  ai_photo_url: string | null;
  staged_photo_url: string | null;
  attributes: Record<string, string>;
  status: "draft" | "priced" | "published";
  artisan_id: string;
  artisan_name: string;
  artisan_location: string;
  craft_type: string;
  gi_tag: string | null;
  market_band_low: string | null;
  market_band_high: string | null;
  final_price: string | null;
  rationale_text: string | null;
  storefront_listing_id: string | null;
  qr_code_id: string | null;
  voice_story_audio_url: string | null;
  gi_tag_verified: boolean | null;
};

export type Review = {
  id: string;
  author_name: string;
  rating: number;
  comment: string;
  verified: boolean;
  created_at: string;
};

export function displayPhotoUrl(p: Product): string | null {
  const url = p.staged_photo_url || p.ai_photo_url || p.raw_photo_url;
  return url && url.startsWith("http") ? url : null;
}

export async function fetchProducts(): Promise<Product[]> {
  const res = await fetch(`${GATEWAY_URL}/products`, { cache: "no-store" });
  if (!res.ok) throw new Error(`gateway returned ${res.status}`);
  return res.json();
}

export async function fetchProduct(id: string): Promise<Product | null> {
  const res = await fetch(`${GATEWAY_URL}/products/${id}`, { cache: "no-store" });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`gateway returned ${res.status}`);
  return res.json();
}

export async function fetchReviews(productId: string): Promise<Review[]> {
  const res = await fetch(`${GATEWAY_URL}/products/${productId}/reviews`, { cache: "no-store" });
  if (!res.ok) return [];
  return res.json();
}

export async function fetchClusterProducts(clusterId: string): Promise<Product[]> {
  const res = await fetch(`${GATEWAY_URL}/clusters/${clusterId}/products`, { cache: "no-store" });
  if (!res.ok) return [];
  return res.json();
}
