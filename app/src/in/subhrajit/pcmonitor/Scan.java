package in.subhrajit.pcmonitor;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.NetworkInterface;
import java.net.Proxy;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.URL;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Looks for PCs on the home network. Sends no key or password while looking. */
final class Scan {
    static final int PORT = 8087;

    /** The phone's own private address on Wi-Fi or Ethernet, or null. VPN adapters are skipped. */
    static String localAddress() throws Exception {
        String found = null;
        for (NetworkInterface n : Collections.list(NetworkInterface.getNetworkInterfaces())) {
            String name = n.getName();
            if (!n.isUp() || n.isLoopback() || !(name.startsWith("wlan") || name.startsWith("eth") || name.startsWith("ap"))) continue;
            for (InetAddress a : Collections.list(n.getInetAddresses())) {
                if (!(a instanceof Inet4Address) || !a.isSiteLocalAddress()) continue;
                if (found == null || name.startsWith("wlan")) found = a.getHostAddress();
            }
        }
        return found;
    }

    /** The phone's Tailscale address, or null when Tailscale is off or not installed. */
    static String tailscaleAddress() throws Exception {
        for (NetworkInterface n : Collections.list(NetworkInterface.getNetworkInterfaces())) {
            if (!n.isUp() || !n.getName().startsWith("tun")) continue;
            for (InetAddress a : Collections.list(n.getInetAddresses())) {
                byte[] b = a.getAddress();
                if (b.length == 4 && b[0] == 100 && (b[1] & 0xc0) == 64) return a.getHostAddress();
            }
        }
        return null;
    }

    /**
     * Returns a JSON list of PCs, or "null" with neither Wi-Fi nor Tailscale. Over Wi-Fi the phone asks its
     * 254 neighbours. Tailscale devices cannot be listed, so there the PC calls the phone and we listen.
     * quick: the PC this phone knows is looked for, so it ends soon after a PC was found.
     */
    static String find(String own, final String tailscale, boolean quick) throws Exception {
        if (own == null && tailscale == null) return "null";
        final List<String> found = new CopyOnWriteArrayList<String>();
        ServerSocket server = null;
        if (tailscale != null) {
            try {
                server = new ServerSocket(PORT, 8, InetAddress.getByName(tailscale));
            } catch (Exception e) {
                // Still search Wi-Fi.
            }
        }
        if (own != null) neighbours(own, found, quick);
        if (server != null && quick && !found.isEmpty()) server.close();
        else if (server != null) {
            // Wait longer when this is the only way left to find the PC.
            listen(server, found.isEmpty() ? 12000 : 4000, found);
            server.close();
        }
        StringBuilder out = new StringBuilder("[");
        for (String entry : found) out.append(out.length() > 1 ? "," : "").append(entry);
        return out.append(']').toString();
    }

    /** Takes the first PC that announces itself. Its address is the one it connected from. */
    static void listen(ServerSocket server, int millis, List<String> found) {
        long end = System.currentTimeMillis() + millis;
        while (System.currentTimeMillis() < end) {
            Socket s = null;
            try {
                server.setSoTimeout((int) Math.max(1, end - System.currentTimeMillis()));
                s = server.accept();
                s.setSoTimeout(1500);
                String line = new BufferedReader(new InputStreamReader(s.getInputStream(), "UTF-8")).readLine();
                Matcher m = Pattern.compile("PCMONITOR ([A-Za-z0-9 ._-]{1,40})").matcher(String.valueOf(line));
                if (!m.matches()) continue;
                String entry = probe(s.getInetAddress().getHostAddress());
                if (entry == null) continue;
                found.add(entry.replace("\"name\":\"\"", "\"name\":\"" + m.group(1) + "\"").replace("}", ",\"via\":\"ts\"}"));
                return;
            } catch (Exception e) {
                // Timed out, or a connection that was not from a PC.
            } finally {
                if (s != null) try { s.close(); } catch (Exception e) { /* already closed */ }
            }
        }
    }

    private static void neighbours(String own, final List<String> found, boolean quick) throws InterruptedException {
        final String base = own.substring(0, own.lastIndexOf('.') + 1);
        ExecutorService pool = Executors.newFixedThreadPool(96);
        for (int i = 1; i < 255; i++) {
            final String host = base + i;
            if (host.equals(own)) continue;
            pool.execute(new Runnable() {
                public void run() {
                    String entry = probe(host);
                    if (entry != null) found.add(entry);
                }
            });
        }
        pool.shutdown();
        // With quick, others get one more second after the first: it may be another PC.
        for (int i = 0, since = 0; i < 300 && since < 10 && !pool.awaitTermination(100, TimeUnit.MILLISECONDS); i++) {
            if (quick && !found.isEmpty()) since++;
        }
        pool.shutdownNow();
    }

    /**
     * For a phone that has not moved to a key of its own yet: asks a PC to prove it holds the old shared key. The key itself is never sent.
     * "ok", "clock" (right PC, clocks differ), "no" (another key), "old" (helper cannot answer) or "down".
     */
    static String identify(String host, String key) {
        HttpURLConnection c = null;
        try {
            byte[] random = new byte[16];
            new java.security.SecureRandom().nextBytes(random);
            String n = hex(random);
            c = connect("http://" + host + ":8086/hello?n=" + n);
            c.setConnectTimeout(2000);
            c.setReadTimeout(4000);
            int code = c.getResponseCode();
            if (code != 200) return code == 401 || code == 404 ? "old" : "down";
            String body = new BufferedReader(new InputStreamReader(c.getInputStream(), "UTF-8")).readLine();
            Matcher proof = Pattern.compile("\"proof\"\\s*:\\s*\"([0-9a-f]{64})\"").matcher(String.valueOf(body));
            Matcher time = Pattern.compile("\"time\"\\s*:\\s*(\\d{9,11})").matcher(String.valueOf(body));
            javax.crypto.Mac mac = javax.crypto.Mac.getInstance("HmacSHA256");
            mac.init(new javax.crypto.spec.SecretKeySpec(key.getBytes("UTF-8"), "HmacSHA256"));
            if (!proof.find() || !proof.group(1).equals(hex(mac.doFinal(("hello\n" + n + "\n" + InetAddress.getByName(host).getHostAddress()).getBytes("UTF-8"))))) return "no";
            if (time.find() && Math.abs(System.currentTimeMillis() / 1000 - Long.parseLong(time.group(1))) > 110) return "clock";
            return "ok";
        } catch (Exception e) {
            return "down";
        } finally {
            if (c != null) c.disconnect();
        }
    }

    private static String hex(byte[] data) { return Link.hex(data); }

    private static String probe(String host) {
        for (int port : Link.PORTS) {
            if (!open(host, port)) continue;
            try {
                Link.Reply r = new Link(null).send(host + ":" + port, "GET", "/hello", new String[0], 1500, 4000);
                if (Pair.isHelper(r)) return "{\"host\":\"" + host + "\",\"name\":\"" + Pair.name(Pair.field(r.text(), "name")) + "\",\"helper\":true}";
            } catch (Exception e) {
                // Some other program.
            }
        }
        return oldHelper(host) ? "{\"host\":\"" + host + "\",\"name\":\"\",\"helper\":true}" : null;
    }

    /** A helper from before 16.5 refuses unsigned requests, which is enough to recognise it. */
    static boolean oldHelper(String host) {
        if (!open(host, 8086)) return false;
        HttpURLConnection c = null;
        try {
            c = connect("http://" + host + ":8086/summary");
            return c.getResponseCode() == 401;
        } catch (Exception e) {
            return false;
        } finally {
            if (c != null) c.disconnect();
        }
    }

    /**
     * Whether this is the PC this phone paired with. Returns "ok:port", "clock" (right PC, clocks differ),
     * "no" (another PC, or this phone was removed there) or "down".
     */
    static String identify(String host, String print, int saved, String id, Link.Signer signer) {
        boolean other = false;
        for (int i = -1; i < Link.PORTS.length; i++) {
            int port = i < 0 ? saved : Link.PORTS[i];
            if (i >= 0 && port == saved || !open(host, port)) continue;
            try {
                Link link = new Link(print);
                Link.Reply r = link.signed(host + ":" + port, "GET", "/summary", id, signer, 2000, 6000);
                if (r.code == 200) return "ok:" + port;
                if (r.code == 401) return Pair.field(r.text(), "why").equals("clock") ? "clock" : "no";
            } catch (Link.WrongPc e) {
                other = true;
            } catch (Exception e) {
                // Nothing useful on this port.
            }
        }
        return other ? "no" : "down";
    }

    private static boolean open(String host, int port) {
        Socket s = new Socket();
        try {
            s.connect(new InetSocketAddress(host, port), 600);
            return true;
        } catch (Exception e) {
            return false;
        } finally {
            try { s.close(); } catch (Exception e) { /* already closed */ }
        }
    }

    private static HttpURLConnection connect(String url) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection(Proxy.NO_PROXY);
        c.setConnectTimeout(1000);
        c.setReadTimeout(2500);
        c.setInstanceFollowRedirects(false);
        return c;
    }
}
