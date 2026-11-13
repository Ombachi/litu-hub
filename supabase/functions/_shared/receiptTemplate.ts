// Branded receipt content aligned to KRA (Kenya Revenue Authority) receipt
// expectations: seller name + KRA PIN, receipt number, date/time, buyer,
// itemised lines, VAT rate/amount (16% standard or exempt), totals, payment
// reference and an eTIMS control-unit invoice number when available.
// Educational tuition is usually VAT-exempt in Kenya; schools set vat_rate.
export type ReceiptData = {
  institutionName: string; kraPin?: string | null; address?: string | null; phone?: string | null;
  email?: string | null; primaryColor?: string | null; logoUrl?: string | null;
  receiptNumber: string; etimsInvoiceNo?: string | null; issuedAt: Date;
  studentName: string; admissionNo?: string | null; buyerPin?: string | null;
  invoiceRef: string; description: string;
  lines: { label: string; amountCents: number }[];
  vatRatePct: number; // 0 = exempt
  amountPaidCents: number; balanceCents: number;
  method: string; providerRef?: string | null; downloadUrl?: string | null;
};

const esc = (s: unknown) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
export const kes = (c: number) => `KES ${(c / 100).toLocaleString("en-KE", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
const safeColor = (c?: string | null) => (c && /^#[0-9a-f]{6}$/i.test(c) ? c : "#1f4f38");
const safeUrl = (u?: string | null) => (u && /^https:\/\//.test(u) ? u : null);

/** VAT is inclusive in the paid amount (Kenyan retail convention). */
export function vatSplit(totalCents: number, ratePct: number) {
  if (!ratePct) return { netCents: totalCents, vatCents: 0 };
  const net = Math.round(totalCents / (1 + ratePct / 100));
  return { netCents: net, vatCents: totalCents - net };
}

export function receiptEmailHtml(d: ReceiptData): string {
  const c = safeColor(d.primaryColor);
  const logo = safeUrl(d.logoUrl);
  const link = safeUrl(d.downloadUrl);
  const { netCents, vatCents } = vatSplit(d.amountPaidCents, d.vatRatePct);
  const row = (k: string, v: string, b = false) =>
    `<tr><td style="padding:6px 0;color:#555;font-size:13px">${esc(k)}</td><td style="padding:6px 0;text-align:right;font-size:13px;${b ? "font-weight:700" : ""}">${esc(v)}</td></tr>`;
  return `<!doctype html><html><body style="margin:0;background:#f5f2ea;font-family:Arial,Helvetica,sans-serif;color:#1a1a1a">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:24px 12px">
<table role="presentation" width="600" cellpadding="0" cellspacing="0" style="max-width:600px;width:100%;background:#fff;border-radius:10px;overflow:hidden">
<tr><td style="background:${c};padding:20px 24px;color:#fff">
${logo ? `<img src="${esc(logo)}" alt="" height="40" style="display:block;margin-bottom:8px;border:0"/>` : ""}
<div style="font-size:20px;font-weight:700">${esc(d.institutionName)}</div>
<div style="font-size:12px;opacity:.85">${[d.address, d.phone, d.email].filter(Boolean).map(esc).join(" · ")}</div>
${d.kraPin ? `<div style="font-size:12px;opacity:.85">KRA PIN: ${esc(d.kraPin)}</div>` : ""}
</td></tr>
<tr><td style="padding:24px">
<div style="font-size:12px;letter-spacing:1px;color:#777">OFFICIAL RECEIPT</div>
<div style="font-size:26px;font-weight:700;color:${c};margin:4px 0 2px">${esc(kes(d.amountPaidCents))}</div>
<div style="font-size:13px;color:#555">received with thanks from <strong>${esc(d.studentName)}</strong>${d.admissionNo ? ` (Adm. ${esc(d.admissionNo)})` : ""}</div>
<table role="presentation" width="100%" style="margin-top:18px;border-top:1px solid #eee">
${row("Receipt No.", d.receiptNumber)}
${d.etimsInvoiceNo ? row("eTIMS Invoice No.", d.etimsInvoiceNo) : ""}
${row("Date & time", d.issuedAt.toLocaleString("en-KE", { timeZone: "Africa/Nairobi" }))}
${row("Invoice", d.invoiceRef)}
${d.buyerPin ? row("Buyer KRA PIN", d.buyerPin) : ""}
${row("Payment method", d.method.replace(/_/g, " ").toUpperCase())}
${d.providerRef ? row("Transaction ref.", d.providerRef) : ""}
</table>
<table role="presentation" width="100%" style="margin-top:12px;border-top:1px solid #eee">
${d.lines.map((l) => row(l.label, kes(l.amountCents))).join("")}
${row(d.vatRatePct ? `Amount excl. VAT` : "Amount (VAT exempt)", kes(netCents))}
${d.vatRatePct ? row(`VAT @ ${d.vatRatePct}%`, kes(vatCents)) : ""}
${row("Total paid", kes(d.amountPaidCents), true)}
${row("Outstanding balance", kes(Math.max(0, d.balanceCents)), true)}
</table>
${link ? `<p style="margin:22px 0 0"><a href="${esc(link)}" style="background:${c};color:#fff;padding:11px 20px;border-radius:8px;text-decoration:none;font-size:14px;display:inline-block">Download PDF receipt</a></p>` : ""}
</td></tr>
<tr><td style="padding:16px 24px;background:#faf8f2;font-size:11px;color:#777">
This is a computer-generated receipt and is valid without a signature. Please quote the receipt number in any enquiry. Powered by Litu Hub.
</td></tr></table></td></tr></table></body></html>`;
}
