// The function, started as Supabase does, against a stand-in for the database and for the
// servers of the browsers: deno test -A supabase/functions/push
import {
  assert,
  assertAlmostEquals,
  assertEquals,
  assertStringIncludes,
} from "jsr:@std/assert@1";
import { decodeBase64Url, encodeBase64Url } from "jsr:@std/encoding@1/base64url";

const DATABASE = "http://127.0.0.1:8911";
const FUNCTION = "http://127.0.0.1:8912/";

type Pushed = { headers: Headers; body: Uint8Array<ArrayBuffer> };

const ECDH = { name: "ECDH", namedCurve: "P-256" };
const bytes = (text: string) => new TextEncoder().encode(text);
const together = (...parts: Uint8Array[]) =>
  Uint8Array.from(parts.flatMap((part) => [...part]));

async function hkdf(
  salt: Uint8Array<ArrayBuffer>,
  secret: Uint8Array<ArrayBuffer>,
  info: Uint8Array<ArrayBuffer>,
  length: number,
) {
  const key = await crypto.subtle.importKey("raw", secret, "HKDF", false, ["deriveBits"]);
  const how = { name: "HKDF", hash: "SHA-256", salt, info };
  return new Uint8Array(await crypto.subtle.deriveBits(how, key, length * 8));
}

/** A phone that was told how to be reached. */
async function phone() {
  const keys = await crypto.subtle.generateKey(ECDH, true, ["deriveBits"]);
  const own = new Uint8Array(await crypto.subtle.exportKey("raw", keys.publicKey));
  const auth = crypto.getRandomValues(new Uint8Array(16));
  return {
    p256dh: encodeBase64Url(own),
    auth: encodeBase64Url(auth),

    /** What it reads in what it receives: RFC 8291. */
    async read(body: Uint8Array<ArrayBuffer>) {
      const salt = body.slice(0, 16);
      const sender = body.slice(21, 21 + body[20]);
      const secret = await crypto.subtle.deriveBits(
        { name: "ECDH", public: await crypto.subtle.importKey("raw", sender, ECDH, true, []) },
        keys.privateKey,
        256,
      );
      const info = together(bytes("WebPush: info\0"), own, sender);
      const input = await hkdf(auth, new Uint8Array(secret), info, 32);
      const key = await hkdf(salt, input, bytes("Content-Encoding: aes128gcm\0"), 16);
      const iv = await hkdf(salt, input, bytes("Content-Encoding: nonce\0"), 12);
      const text = new TextDecoder().decode(
        await crypto.subtle.decrypt(
          { name: "AES-GCM", iv },
          await crypto.subtle.importKey("raw", key, "AES-GCM", false, ["decrypt"]),
          body.slice(21 + body[20]),
        ),
      );
      return JSON.parse(text.slice(0, text.lastIndexOf("\x02")));
    },
  };
}

Deno.test("sends what is due, that only the phone can read", async () => {
  // deno-lint-ignore no-explicit-any
  let kept: any = null;
  let url: string | undefined;
  let due: unknown[] = [];
  const dropped: string[] = [];
  const pushed = new Map<string, Pushed>();

  const database = Deno.serve({ port: 8911, onListen() {} }, async (request) => {
    const path = new URL(request.url).pathname.split("/").pop()!;
    if (request.url.includes("/phones/")) {
      const body = new Uint8Array(await request.arrayBuffer());
      pushed.set(path, { headers: request.headers, body });
      return new Response(null, { status: { gone: 410, busy: 503 }[path] ?? 201 });
    }
    // Refused as a bearer: it isn't a JWT.
    assertEquals(request.headers.get("apikey"), "sb_secret_test");
    assertEquals(request.headers.get("authorization"), null);
    const args = await request.json();
    switch (path) {
      case "keep_push_sender":
        if (args.sender_keys && !kept) [kept, url] = [args.sender_keys, args.sender_url];
        return Response.json(kept);
      case "take_due_push_notices":
        return Response.json(due.splice(0));
      case "drop_push_device":
        dropped.push(args.device_endpoint);
        return new Response(null, { status: 204 });
    }
    return new Response(null, { status: 404 });
  });
  const started = new Deno.Command(Deno.execPath(), {
    args: ["run", "-A", new URL("index.ts", import.meta.url).pathname],
    env: {
      DENO_SERVE_ADDRESS: "tcp:127.0.0.1:8912",
      SUPABASE_URL: DATABASE,
      SUPABASE_SECRET_KEYS: JSON.stringify({ default: "sb_secret_test" }),
      NO_PROXY: "127.0.0.1",
    },
  }).spawn();

  try {
    const post = async () => await (await fetch(FUNCTION, { method: "POST" })).json();
    for (let attempt = 0; attempt < 100; attempt++) {
      try {
        await (await fetch(FUNCTION, { method: "OPTIONS" })).body?.cancel();
        break;
      } catch {
        await new Promise((resolve) => setTimeout(resolve, 300));
      }
    }

    // The same key each time, or every phone would have to be asked again.
    const { publicKey } = await (await fetch(FUNCTION)).json();
    assertEquals(decodeBase64Url(publicKey).length, 65);
    assertEquals(await (await fetch(FUNCTION)).json(), { publicKey });
    assertEquals(url, `${DATABASE}/functions/v1/push`);
    assertEquals(await post(), { sent: 0 });

    const { p256dh, auth, read } = await phone();
    const text = { title: "Rex", body: "Milbemax · Rage\nDemain à 8 h 30 : Contrôle" };
    const to = (name: string, until: string | null = null) => ({
      ...{ endpoint: `${DATABASE}/phones/${name}`, p256dh, auth, until },
      ...text,
    });
    due = [
      to("vaccine"),
      to("gone"),
      to("busy"),
      to("dose", new Date(Date.now() + 3600_000).toISOString()),
    ];
    assertEquals(await post(), { sent: 2 });
    assertEquals(dropped, [`${DATABASE}/phones/gone`]);

    const { headers, body } = pushed.get("vaccine")!;
    assertEquals(await read(body), text);
    assertEquals([headers.get("ttl"), headers.get("urgency")], ["43200", "normal"]);
    // Nobody wants to hear of a dose once it is too late to give it.
    const dose = pushed.get("dose")!.headers;
    assertAlmostEquals(Number(dose.get("ttl")), 3600, 10);
    assertEquals(dose.get("urgency"), "high");

    // Signed with the key the phone was given.
    const [, token, key] = headers.get("authorization")!.match(/^vapid t=(.*), k=(.*)$/)!;
    assertEquals(key, publicKey);
    const [head, claims, signature] = token.split(".");
    assertStringIncludes(new TextDecoder().decode(decodeBase64Url(claims)), DATABASE);
    const ecdsa = { name: "ECDSA", namedCurve: "P-256", hash: "SHA-256" };
    assert(
      await crypto.subtle.verify(
        ecdsa,
        await crypto.subtle.importKey("raw", decodeBase64Url(key), ecdsa, true, ["verify"]),
        decodeBase64Url(signature),
        bytes(`${head}.${claims}`),
      ),
    );
  } finally {
    started.kill();
    await started.status;
    await database.shutdown();
  }
});
