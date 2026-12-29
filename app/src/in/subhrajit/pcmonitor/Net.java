package in.subhrajit.pcmonitor;

import android.content.Context;
import android.util.Base64;
import java.net.HttpURLConnection;
import java.net.Proxy;
import java.net.URL;

/** Every request to the PC goes through here, from the app, the widget and the background check. */
final class Net {
    /** Made-up reply codes for the page: 495 another PC answered, 496 the encryption itself failed. */
    static final int WRONG_PC = 495, NOT_ENCRYPTED = 496;
    interface Watcher { void changed(); }
    static volatile Watcher watcher;

    private static Link link;
    private static String linkPrint = "";
    private static long movedAt;
    private static boolean moving;

    private static synchronized Link link(String print) throws Exception {
        if (link == null || !linkPrint.equals(print)) { link = new Link(print); linkPrint = print; }
        return link;
    }

    /** Requests that are under way go on. Android reuses an open connection only for the same Link. */
    static synchronized void fresh() { link = null; }

    static Link.Reply request(Context c, String method, String host, String path) {
        Link.Reply r = new Link.Reply();
        try {
            int read = method.equals("POST") ? 20000 : 6000;
            Store.Phone p = Store.phone(c);
            if (p != null) {
                // With a key of its own, this phone never uses an unencrypted connection again.
                if (p.key == null) return problem(401, "{\"why\":\"keylost\"}");
                return link(p.print).signed(host + ":" + p.port, method, path, p.id, Store.signer(p.key), 3000, read);
            }
            String old = Store.old(c);
            if (old == null) return problem(401, "{\"why\":\"nokey\"}");
            r = plain(method, host, path, old, read);
            if (r.code == 200) move(c, host, old);
            return r;
        } catch (Link.WrongPc e) {
            return problem(WRONG_PC, "");
        } catch (javax.net.ssl.SSLHandshakeException e) {   // a connection that merely dropped is not one of these
            return problem(NOT_ENCRYPTED, String.valueOf(e.getMessage()));
        } catch (java.security.GeneralSecurityException e) {
            return problem(NOT_ENCRYPTED, "This phone could not use its key: " + e);
        } catch (java.security.ProviderException e) {
            return problem(NOT_ENCRYPTED, "This phone could not use its key: " + e);
        } catch (Exception e) {
            return problem(0, String.valueOf(e.getMessage()));
        }
    }

    private static Link.Reply problem(int code, String text) {
        Link.Reply r = new Link.Reply();
        r.code = code;
        try { r.body = text.getBytes("UTF-8"); } catch (Exception e) { /* always available */ }
        return r;
    }

    /** For a helper older than 16.5, and for the moment before this phone has moved. */
    private static Link.Reply plain(String method, String host, String path, String key, int read) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL("http://" + host + ":8086" + path).openConnection(Proxy.NO_PROXY);
        try {
            c.setConnectTimeout(3000);
            c.setReadTimeout(read);
            c.setInstanceFollowRedirects(false);
            c.setRequestMethod(method);
            String time = String.valueOf(System.currentTimeMillis() / 1000), nonce = Link.random(16);
            c.setRequestProperty("X-Device", Pair.name(android.os.Build.MODEL));
            c.setRequestProperty("X-Time", time);
            c.setRequestProperty("X-Nonce", nonce);
            c.setRequestProperty("X-Sig", Pair.mac(key.getBytes("UTF-8"), method + "\n" + path + "\n" + time + "\n" + nonce));
            if (method.equals("POST")) {
                c.setDoOutput(true);
                c.setFixedLengthStreamingMode(0);
                c.getOutputStream().close();
            }
            Link.Reply r = new Link.Reply();
            r.code = c.getResponseCode();
            if (r.code == 200) r.body = Link.read(c.getInputStream());
            return r;
        } finally {
            c.disconnect();
        }
    }

    /** Swaps the old shared key for this phone's own, in the background and at most once a minute. */
    private static void move(Context any, final String host, final String old) {
        synchronized (Net.class) {
            if (moving || System.currentTimeMillis() - movedAt < 60000) return;
            moving = true;
            movedAt = System.currentTimeMillis();
        }
        final Context c = any.getApplicationContext();
        new Thread(new Runnable() {
            public void run() {
                try {
                    String[] offer = Store.offer(c);
                    Pair.Result r = Pair.move(host, old, offer[0], Base64.decode(offer[1], Base64.NO_WRAP), Pair.name(android.os.Build.MODEL));
                    // Pairing or Forget this PC may have finished in the meantime, and then this result is out of date.
                    synchronized (Store.class) {
                        if (Store.phone(c) != null || !old.equals(Store.old(c))) return;
                        if (r.state.equals("ok")) Store.save(c, r.id, r.key, r.print, r.port);
                        else Pc.prefs(c).edit().putString("moveState", r.state).putString("moveWhy", r.why).apply();
                    }
                    Watcher w = watcher;
                    if (w != null) w.changed();
                } finally {
                    synchronized (Net.class) { moving = false; }
                }
            }
        }, "move").start();
    }

    static String identify(Context c, String host) {
        Store.Phone p = Store.phone(c);
        if (p == null) {
            String old = Store.old(c);
            return old == null ? "no" : Scan.identify(host, old);
        }
        if (p.key == null) return "no";
        String s = Scan.identify(host, p.print, p.port, p.id, Store.signer(p.key));
        if (!s.startsWith("ok:")) return s;
        int port = Integer.parseInt(s.substring(3));
        if (port != p.port) Store.port(c, port);
        return "ok";
    }
}
