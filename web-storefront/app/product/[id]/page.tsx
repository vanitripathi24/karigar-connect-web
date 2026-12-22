import Link from "next/link";
import { notFound } from "next/navigation";
import { fetchProduct, fetchReviews, displayPhotoUrl } from "@/lib/gateway";
import BuyBar from "@/app/components/BuyBar";

export default async function ProductPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const product = await fetchProduct(id);
  if (!product) notFound();

  const reviews = await fetchReviews(id);
  const photo = displayPhotoUrl(product);
  const avgRating = reviews.length
    ? (reviews.reduce((s, r) => s + r.rating, 0) / reviews.length).toFixed(1)
    : null;
  const attrs = product.attributes || {};

  return (
    <main className="mx-auto min-h-screen max-w-md bg-white pb-32 shadow-xl">
      <header className="sticky top-0 z-40 flex items-center justify-between border-b border-black/5 bg-sand/95 px-4 py-3 backdrop-blur">
        <Link href="/" className="font-serif text-lg font-bold text-terracotta">
          KarigarConnect
        </Link>
        <span className="hidden shrink-0 rounded-full bg-terracotta/10 px-2 py-0.5 text-[11px] font-bold text-terracotta sm:inline-block">
          SIH 2026 · PS 90
        </span>
      </header>

      <div className="relative aspect-square w-full bg-terracotta/10">
        {photo ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={photo} alt={product.title_en ?? "Product"} className="h-full w-full object-cover" />
        ) : (
          <div className="flex h-full w-full items-center justify-center text-terracotta/40">
            no AI-enhanced photo yet
          </div>
        )}
        {product.staged_photo_url && (
          <span className="absolute left-3 top-3 rounded-full bg-white/90 px-3 py-1 text-xs font-semibold text-secondary shadow">
            ✨ AI-Enhanced Studio Photo
          </span>
        )}
      </div>

      <section className="flex flex-col gap-3 px-4 pt-4">
        <div>
          <h1 className="font-serif text-2xl font-semibold leading-tight">
            {product.title_en ?? "Listing pending — run the cataloging pipeline"}
          </h1>
          {product.title_hi && <p className="text-sm text-charcoal/70">{product.title_hi}</p>}
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {avgRating && (
            <div className="flex items-center gap-1 rounded-md bg-ochre/20 px-2 py-0.5">
              <span className="text-sm font-bold">{avgRating}</span>
              <span className="text-xs text-charcoal/60">({reviews.length} reviews)</span>
            </div>
          )}
          {product.gi_tag && (
            <span className="inline-flex items-center gap-1 rounded-full border border-sage/40 bg-sage/10 px-2.5 py-0.5 text-xs font-semibold text-sage">
              ✓ {product.gi_tag_verified ? "GI Verified" : "GI Tag"}: {product.gi_tag}
            </span>
          )}
        </div>

        <div className="flex flex-col gap-2 rounded-xl border border-black/10 p-4 shadow-sm">
          <div className="flex items-baseline gap-3">
            <span className="text-3xl font-extrabold text-terracotta">
              {product.final_price ? `₹${product.final_price}` : "Pricing pending"}
            </span>
            {product.market_band_low && product.market_band_high && (
              <span className="text-sm text-charcoal/50">
                market ₹{product.market_band_low}–₹{product.market_band_high}
              </span>
            )}
          </div>
          {product.rationale_text && <p className="text-xs text-charcoal/70">{product.rationale_text}</p>}
        </div>

        <div className="flex gap-3 rounded-xl border border-secondary/40 bg-gradient-to-br from-white to-sand p-4 shadow-sm">
          <div className="h-16 w-16 flex-shrink-0 rounded-full border-2 border-terracotta bg-white" />
          <div className="flex-1">
            <h2 className="font-serif text-base font-bold">{product.artisan_name}</h2>
            <p className="text-sm font-semibold text-terracotta">{product.craft_type}</p>
            <p className="text-xs text-charcoal/60">{product.artisan_location}</p>
            {product.qr_code_id ? (
              <Link
                href={`/provenance/${product.id}`}
                className="mt-2 inline-block rounded-full bg-terracotta px-3 py-1.5 text-xs font-bold text-white"
              >
                ▶ Listen to Artisan Story
              </Link>
            ) : (
              <p className="mt-2 text-xs text-charcoal/40">Provenance passport not generated yet</p>
            )}
          </div>
        </div>

        {product.description_en && (
          <div className="rounded-xl border border-black/10 p-4 shadow-sm">
            <h3 className="font-serif text-base font-semibold">About this product · शिल्प विवरण</h3>
            <p className="mt-2 text-sm leading-relaxed text-charcoal/80">{product.description_en}</p>
            {product.description_hi && <p className="mt-2 text-sm leading-relaxed text-charcoal/60">{product.description_hi}</p>}
            {Object.keys(attrs).length > 0 && (
              <div className="mt-3 grid grid-cols-2 gap-2 border-t border-black/10 pt-3">
                {Object.entries(attrs).map(([k, v]) => (
                  <div key={k} className="rounded-lg bg-sand p-2">
                    <p className="text-[11px] text-charcoal/50">{k}</p>
                    <p className="text-sm font-bold">{String(v)}</p>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        <div className="flex flex-col gap-2.5">
          <h3 className="font-serif text-base font-semibold">Customer Reviews ({reviews.length})</h3>
          {reviews.map((r) => (
            <div key={r.id} className="rounded-xl border border-black/10 p-3 shadow-sm">
              <div className="flex items-center justify-between">
                <span className="text-sm font-bold">{r.author_name}</span>
                <span className="text-secondary">{"★".repeat(r.rating)}</span>
              </div>
              <p className="mt-1 text-sm text-charcoal/70">&ldquo;{r.comment}&rdquo;</p>
            </div>
          ))}
          {reviews.length === 0 && <p className="text-sm text-charcoal/50">No reviews yet.</p>}
        </div>
      </section>

      <BuyBar listingId={product.storefront_listing_id} price={product.final_price} />
    </main>
  );
}
