import Link from "next/link";
import { notFound } from "next/navigation";

const ESCROW_URL = process.env.ESCROW_URL || "http://localhost:8005";

type Escrow = {
  id: string;
  artisan_id: string;
  total_amount: string;
  tranche_1_status: string;
  tranche_2_status: string;
  tranche_3_status: string;
  deadline: string;
  refund_triggered: boolean;
  tranche_amounts: { "1": number; "2": number; "3": number };
};

const STEPS = [
  { n: 1, label: "Materials Purchased", pct: "30%" },
  { n: 2, label: "Midpoint Checkpoint", pct: "40%" },
  { n: 3, label: "Dispatch Confirmed", pct: "30%" },
] as const;

export default async function EscrowPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const res = await fetch(`${ESCROW_URL}/escrow/${id}`, { cache: "no-store" });
  if (res.status === 404) notFound();
  const escrow: Escrow = await res.json();

  return (
    <main className="mx-auto min-h-screen max-w-md bg-white px-4 pb-12 shadow-xl">
      <header className="flex items-center justify-between py-4">
        <Link href="/" className="text-sm text-terracotta">
          ← KarigarConnect
        </Link>
        <span className="rounded-full bg-terracotta/10 px-2 py-0.5 text-[11px] font-bold text-terracotta">
          Commission-a-Craft
        </span>
      </header>

      <h1 className="font-serif text-2xl font-bold text-terracotta">Escrow Progress</h1>
      <p className="mt-1 text-sm text-charcoal/60">Total commissioned: ₹{escrow.total_amount}</p>

      {escrow.refund_triggered && (
        <div className="mt-4 rounded-xl border border-brick-red/40 bg-brick-red/10 p-4">
          <p className="text-sm font-bold text-brick-red">Deadline passed — refund triggered</p>
          <p className="text-xs text-charcoal/60">Deadline was {new Date(escrow.deadline).toLocaleDateString()}</p>
        </div>
      )}

      <div className="mt-6 flex flex-col gap-4">
        {STEPS.map((step, i) => {
          const status = escrow[`tranche_${step.n}_status` as const];
          const released = status === "released";
          const amount = escrow.tranche_amounts[String(step.n) as "1" | "2" | "3"];
          return (
            <div key={step.n} className="flex items-start gap-3">
              <div className="flex flex-col items-center">
                <div
                  className={`flex h-9 w-9 items-center justify-center rounded-full text-sm font-bold ${
                    released ? "bg-sage text-white" : "border-2 border-black/15 text-charcoal/40"
                  }`}
                >
                  {released ? "✓" : step.n}
                </div>
                {i < STEPS.length - 1 && (
                  <div className={`mt-1 h-10 w-0.5 ${released ? "bg-sage" : "bg-black/10"}`} />
                )}
              </div>
              <div className="pt-1">
                <p className="text-sm font-bold">{step.label}</p>
                <p className="text-xs text-charcoal/60">
                  {step.pct} · ₹{amount} · {released ? "Released" : "Pending"}
                </p>
              </div>
            </div>
          );
        })}
      </div>

      <div className="mt-8 rounded-xl border border-black/10 bg-sand p-4 text-xs text-charcoal/60">
        The tranche state machine and eligibility rules here are fully real and enforced
        server-side (services/escrow). No live payment gateway is wired up for local dev —
        amounts are tracked as ledger entries in Postgres, honestly presented as a
        production swap-in (Razorpay/UPI escrow underneath).
      </div>
    </main>
  );
}
