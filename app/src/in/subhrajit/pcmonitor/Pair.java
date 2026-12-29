package in.subhrajit.pcmonitor;

import java.net.InetAddress;
import java.net.HttpURLConnection;
import java.net.Proxy;
import java.net.URL;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Locale;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/**
 * Gives this phone a key of its own on the PC. The phone makes the key and sends it, encrypted, only after the
 * person has compared a six digit code, tapped "Codes match" here and clicked Yes on the PC. The code depends on
 * the certificate each side sees, so someone in between causes different codes. The phone promises its values
 * before it sees the PC's random number, so nobody can search for values that give a matching code.
 */
final class Pair {
    interface Screen {
        void code(String code);
        /** The person tapped "Codes match". */
        boolean confirmed();
        boolean cancelled();
    }

    /** state is "ok", "denied", "old", "busy", "full", "timeout", "noprompt", "wrong", "insecure", "cancelled" or "fail". */
    static final class Result {
        String state, why = "", id = "", print = "", ts = "", lan = "";
        byte[] key;
        int port;
        Result(String state) { this.state = state; }
        Result(String state, String why) { this.state = state; this.why = why; }
    }

    /** The whole pairing, however slowly the other side answers. The PC's box closes after 60 seconds. */
    private static final int TOTAL_SECONDS = 90;

    static Result run(final String host, final String name, final Screen screen) {
        final long end = System.nanoTime() + TimeUnit.SECONDS.toNanos(TOTAL_SECONDS);
        // Socket timeouts restart with every byte, so a reply sent in drips could outlast them. The exchange
        // therefore runs on its own thread, and whatever it does after the limit is ignored.
        FutureTask<Result> work = new FutureTask<Result>(new Callable<Result>() {
            public Result call() { return exchange(host, name, screen, end); }
        });
        Thread thread = new Thread(work, "pairing");
        thread.setDaemon(true);
        thread.start();
        try {
            return work.get(Math.max(0, end - System.nanoTime()), TimeUnit.NANOSECONDS);
        } catch (TimeoutException e) {
            work.cancel(true);
            return new Result("timeout");
        } catch (InterruptedException e) {
            work.cancel(true);
            Thread.currentThread().interrupt();
            return new Result("fail");
        } catch (ExecutionException e) {
            return new Result("fail");
        }
    }

    private static int left(long end, int most) { return (int) Math.max(1, Math.min(most, TimeUnit.NANOSECONDS.toMillis(end - System.nanoTime()))); }

    private static Result exchange(String host, String name, Screen screen, long end) {
        try {
            int port = 0;
            Link link = null;
            Exception problem = null;
            for (int p : Link.PORTS) {
                try {
                    Link l = new Link(null);
                    if (!isHelper(l.send(host + ":" + p, "GET", "/hello", new String[0], left(end, 3000), left(end, 6000)))) continue;
                    link = l;
                    port = p;
                    break;
                } catch (javax.net.ssl.SSLException e) {
                    problem = e;   // something is there, but it could not be encrypted
                } catch (Exception e) {
                    // nothing on this port
                }
            }
            if (link == null) {
                if (problem != null) return new Result("insecure", String.valueOf(problem.getMessage()));
                return new Result(Scan.oldHelper(host) ? "old" : "fail");
            }
            String base = host + ":" + port;
            byte[] key = new byte[32];
            new SecureRandom().nextBytes(key);
            String id = Link.random(8), random = Link.random(32), hash = Link.hex(sha(key));
            String values = random + "\n" + id + "\n" + name + "\n" + hash;
            String promise = hashOf("pcmonitor-promise-1\n" + values);

            Link.Reply r = link.send(base, "POST", "/pair/start?c=" + promise, new String[0], left(end, 3000), left(end, 8000));
            if (r.code == 429) return new Result("busy");
            if (r.code == 409) return new Result("full");
            String pc = field(r.text(), "pc");
            if (r.code != 200 || !pc.matches("[0-9a-f]{64}")) return new Result("fail");
            r = link.send(base, "POST", "/pair/show", new String[] { "X-Random", random, "X-Phone", id, "X-Device", name, "X-Key-Hash", hash }, left(end, 3000), left(end, 8000));
            if (r.code == 429) return new Result("busy");
            if (r.code != 200) return new Result("fail");
            if (end - System.nanoTime() <= 0) return new Result("timeout");
            screen.code(code(values, pc, link.fingerprint()));

            boolean yes = false;
            while (end - System.nanoTime() > TimeUnit.SECONDS.toNanos(1)) {
                if (screen.cancelled()) return new Result("cancelled");
                Thread.sleep(yes ? 200 : 1000);
                try {
                    if (!yes) {
                        r = link.send(base, "GET", "/pair/result?c=" + promise, new String[0], left(end, 3000), left(end, 8000));
                        if (r.code != 200) return new Result("fail");
                        String s = field(r.text(), "state");
                        if (s.equals("waiting")) continue;
                        if (!s.equals("yes")) return new Result(s.equals("timeout") || s.equals("noprompt") ? s : "denied");
                        yes = true;
                    }
                    if (!screen.confirmed() || screen.cancelled()) continue;
                    // Both sides have confirmed. Only now does the key leave the phone.
                    r = link.send(base, "POST", "/pair/key", new String[] { "X-Key", base64(key) }, left(end, 3000), left(end, 8000));
                } catch (Link.WrongPc e) {
                    return new Result("wrong");
                } catch (java.io.IOException blip) {
                    continue;   // one dropped request must not end the pairing
                }
                if (r.code != 200) return new Result("fail");
                Result ok = new Result("ok");
                ok.id = id; ok.key = key; ok.port = port; ok.print = link.fingerprint();
                ok.ts = address(field(r.text(), "ts"));
                ok.lan = address(field(r.text(), "lan"));
                return ok;
            }
            return new Result("timeout");
        } catch (Link.WrongPc e) {
            return new Result("wrong");
        } catch (javax.net.ssl.SSLException e) {
            return new Result("insecure", String.valueOf(e.getMessage()));
        } catch (Exception e) {
            return new Result("fail", String.valueOf(e.getMessage()));
        }
    }

    /**
     * Swaps the key that phones before 16.5 shared for one of this phone's own, without asking anyone: whoever holds
     * the old key already has full control. Nothing old may be thrown away until this returns "ok". The same id and
     * key can be sent again after a lost reply. State: "ok", "oldhelper", "down", "no", "full" or "failed".
     */
    static Result move(String host, String old, String id, byte[] key, String name) {
        Result out = new Result("down");
        try {
            String n = Link.random(16), at = InetAddress.getByName(host).getHostAddress();
            HttpURLConnection c = (HttpURLConnection) new URL("http://" + host + ":8086/hello?n=" + n).openConnection(Proxy.NO_PROXY);
            String hello;
            try {
                c.setConnectTimeout(3000);
                c.setReadTimeout(5000);
                c.setInstanceFollowRedirects(false);
                int code = c.getResponseCode();
                if (code == 401 || code == 404) return new Result("oldhelper");
                if (code != 200) return out;
                hello = new String(Link.read(c.getInputStream()), "UTF-8");
            } finally {
                c.disconnect();
            }
            byte[] secret = old.getBytes("UTF-8");
            if (!field(hello, "proof").equals(mac(secret, "hello\n" + n + "\n" + at))) return new Result("no");
            String port = field(hello, "tlsPort"), print = field(hello, "tlsPrint");
            if (port.isEmpty()) return new Result("oldhelper");
            // The PC proves these with the old key, so nobody in between can point the phone elsewhere.
            if (!field(hello, "tlsProof").equals(mac(secret, "tls\n" + n + "\n" + at + "\n" + port + "\n" + print))) return new Result("no");
            if (port.equals("0")) return new Result("failed", "The PC helper could not start its encrypted connection. Run Install.bat again on the PC.");
            out.port = Integer.parseInt(port);
            out.print = print;
            Link link = new Link(print);
            String base = host + ":" + port, time = String.valueOf(System.currentTimeMillis() / 1000), nonce = Link.random(16);
            String sig = mac(secret, "MOVE\n" + id + "\n" + name + "\n" + base64(key) + "\n" + print + "\n" + time + "\n" + nonce);
            Link.Reply r = link.send(base, "POST", "/move", new String[] { "X-Phone", id, "X-Device", name, "X-Key", base64(key), "X-Time", time, "X-Nonce", nonce, "X-Sig", sig }, 4000, 8000);
            if (r.code == 409) return new Result("full");
            if (r.code != 200) return new Result("failed", field(r.text(), "why").equals("clock") ? "The clocks on the phone and PC differ. Turn on automatic time on both." : "The PC refused the change (" + r.code + ").");
            r = link.signed(base, "GET", "/summary", id, signer(key), 4000, 8000);
            if (r.code != 200) return new Result("failed", "The PC did not accept the new key (" + r.code + ").");
            out.state = "ok";
            out.id = id;
            out.key = key;
            return out;
        } catch (Exception e) {
            // With a port, the PC was there and proved itself, but the encrypted connection did not work.
            return out.port == 0 ? out : new Result("failed", "Could not open the encrypted connection on port " + out.port + ": " + e.getMessage());
        }
    }

    static boolean isHelper(Link.Reply r) { return r.code == 200 && field(r.text(), "app").equals("pcmonitor"); }

    static Link.Signer signer(final byte[] key) {
        return new Link.Signer() { public byte[] sign(byte[] text) throws Exception {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(key, "HmacSHA256"));
            return mac.doFinal(text);
        } };
    }

    static String mac(byte[] key, String text) throws Exception { return Link.hex(signer(key).sign(text.getBytes("UTF-8"))); }

    static String code(String values, String pc, String print) throws Exception {
        String h = hashOf("pcmonitor-code-1\n" + values + "\n" + pc + "\n" + print);
        return String.format(Locale.US, "%06d", Long.parseLong(h.substring(0, 12), 16) % 1000000);
    }

    /** The PC accepts exactly these characters. */
    static String name(String model) {
        String s = String.valueOf(model).replaceAll("[^A-Za-z0-9 ._+-]", "").trim();
        if (s.length() > 40) s = s.substring(0, 40).trim();
        return s.isEmpty() ? "Phone" : s;
    }

    static String field(String json, String name) {
        Matcher m = Pattern.compile("\"" + name + "\"\\s*:\\s*\"([^\"]*)\"").matcher(json);
        return m.find() ? m.group(1) : "";
    }

    private static String address(String s) { return s.matches("[0-9.]{7,15}") ? s : ""; }
    private static byte[] sha(byte[] data) throws Exception { return MessageDigest.getInstance("SHA-256").digest(data); }
    private static String hashOf(String text) throws Exception { return Link.hex(sha(text.getBytes("UTF-8"))); }

    // Android has its own Base64 and Java's arrived in Android 8, so 32 bytes are written out here.
    static String base64(byte[] d) {
        String set = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < d.length; i += 3) {
            int v = (d[i] & 255) << 16 | (i + 1 < d.length ? (d[i + 1] & 255) << 8 : 0) | (i + 2 < d.length ? d[i + 2] & 255 : 0);
            out.append(set.charAt(v >> 18)).append(set.charAt(v >> 12 & 63))
               .append(i + 1 < d.length ? set.charAt(v >> 6 & 63) : '=').append(i + 2 < d.length ? set.charAt(v & 63) : '=');
        }
        return out.toString();
    }
}
