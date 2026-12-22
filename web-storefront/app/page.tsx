import Link from "next/link";
import { fetchProducts, displayPhotoUrl } from "@/lib/gateway";

export default async function Home() {
  const products = await fetchProducts();
  const published = products.filter((p) => p.status === "published");
  const rest = products.filter((p) => p.status !== "published");

  return (
    <main className="mx-auto max-w-5xl px-4 py-8">
      <h1 className="font-serif text-3xl font-bold text-terracotta">Karigar Connect</h1>
      <p className="mt-1 text-charcoal/70">Handcrafted goods, direct from the artisan.</p>

      <section className="mt-8">
        <h2 className="font-serif text-xl font-semibold">Live on the storefront</h2>
        <div className="mt-4 grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4">
          {published.map((p) => (
            <ProductCard key={p.id} id={p.id} title={p.title_en} price={p.final_price} photo={displayPhotoUrl(p)} />
          ))}
        </div>
        {published.length === 0 && (
          <p className="mt-2 text-sm text-charcoal/60">
            No products published yet — run the pipeline and hit /publish/all.
          </p>
        )}
      </section>

      {rest.length > 0 && (
        <section className="mt-10">
          <h2 className="font-serif text-xl font-semibold">Other seeded products (not yet published)</h2>
          <div className="mt-4 grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4">
            {rest.map((p) => (
              <ProductCard key={p.id} id={p.id} title={p.title_en} price={p.final_price} photo={displayPhotoUrl(p)} />
            ))}
          </div>
        </section>
      )}
    </main>
  );
}

function ProductCard({
  id,
  title,
  price,
  photo,
}: {
  id: string;
  title: string | null;
  price: string | null;
  photo: string | null;
}) {
  return (
    <Link
      href={`/product/${id}`}
      className="rounded-xl border border-black/10 bg-white p-2 shadow-sm transition hover:shadow-md"
    >
      <div className="aspect-square overflow-hidden rounded-lg bg-terracotta/10">
        {photo ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={photo} alt={title ?? "Product"} className="h-full w-full object-cover" />
        ) : (
          <div className="flex h-full w-full items-center justify-center text-terracotta/40">no photo yet</div>
        )}
      </div>
      <p className="mt-2 truncate text-sm font-semibold">{title ?? "Untitled listing"}</p>
      <p className="text-sm font-bold text-terracotta">{price ? `₹${price}` : "Pricing pending"}</p>
    </Link>
  );
}
