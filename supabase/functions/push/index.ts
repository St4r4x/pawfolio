// Sends the notifications of the web version. A browser can't plan any by itself: the app
// leaves what to announce in the database, see the migration "push_notices".
//
//   GET   the public key, that a browser needs to accept what is sent from here
//   POST  sends what is due, and nothing else: the database asks for it every five minutes
//
// Anyone may call it, without a password: it takes no order and gives nothing away.
import {
  ApplicationServer,
  exportApplicationServerKey,
  exportVapidKeys,
  generateVapidKeys,
  importVapidKeys,
  PushMessageError,
  Urgency,
} from "jsr:@negrel/webpush@0.5.0";

type Notice = {
  endpoint: string;
  p256dh: string;
  auth: string;
  title: string;
  body: string;
  until: string | null;
};

const SUPABASE = Deno.env.get("SUPABASE_URL")!;
/** Supabase gives its functions every secret key of the project, by name. */
const KEY: string = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")!).default;

/** Where Apple or Google can complain about what is sent. */
const CONTACT = "https://github.com/St4r4x/pawfolio";

/** How long a phone that is off may take to receive what doesn't say until when it is true. */
const HALF_A_DAY = 12 * 60 * 60;

const HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
};

async function database(name: string, args: Record<string, unknown> = {}) {
  const answer = await fetch(`${SUPABASE}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: { apikey: KEY, "content-type": "application/json" },
    body: JSON.stringify(args),
  });
  if (!answer.ok) throw new Error(`${name}: ${answer.status} ${await answer.text()}`);
  const text = await answer.text();
  return text ? JSON.parse(text) : null;
}

/** The key pair, made the first time. Changed, every phone would have to be asked again. */
async function vapidKeys(): Promise<CryptoKeyPair> {
  const keep = (keys: unknown) =>
    database("keep_push_sender", {
      sender_url: `${SUPABASE}/functions/v1/push`,
      sender_keys: keys,
    });
  const kept = await keep(null) ??
    await keep(await exportVapidKeys(await generateVapidKeys({ extractable: true })));
  return importVapidKeys(kept);
}

async function send(server: ApplicationServer, notice: Notice): Promise<boolean> {
  const left = notice.until && Math.floor((Date.parse(notice.until) - Date.now()) / 1000);
  try {
    await server
      .subscribe({
        endpoint: notice.endpoint,
        keys: { p256dh: notice.p256dh, auth: notice.auth },
      })
      .pushTextMessage(JSON.stringify({ title: notice.title, body: notice.body }), {
        ttl: Math.max(left || HALF_A_DAY, 0),
        // A dose, which has a time of its own.
        urgency: notice.until ? Urgency.High : Urgency.Normal,
      });
    return true;
  } catch (error) {
    if (error instanceof PushMessageError && [404, 410].includes(error.response.status)) {
      await database("drop_push_device", { device_endpoint: notice.endpoint });
    } else {
      // Not its address: whoever knows it could write to that phone.
      console.error(`${new URL(notice.endpoint).host}: ${error}`);
    }
    return false;
  }
}

async function sendAll(): Promise<number> {
  const notices: Notice[] = await database("take_due_push_notices");
  if (notices.length === 0) return 0;
  const server = await ApplicationServer.new({
    contactInformation: CONTACT,
    vapidKeys: await vapidKeys(),
  });
  const sent = await Promise.all(notices.map((notice) => send(server, notice)));
  return sent.filter(Boolean).length;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response(null, { headers: HEADERS });
  try {
    return Response.json(
      request.method === "GET"
        ? { publicKey: await exportApplicationServerKey(await vapidKeys()) }
        : { sent: await sendAll() },
      { headers: HEADERS },
    );
  } catch (error) {
    console.error(error);
    return Response.json({ error: "Try again later" }, { status: 500, headers: HEADERS });
  }
});
