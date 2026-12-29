package in.subhrajit.pcmonitor;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.Proxy;
import java.net.URL;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.security.cert.CertificateException;
import java.security.cert.X509Certificate;
import java.util.Locale;
import javax.net.ssl.HostnameVerifier;
import javax.net.ssl.HttpsURLConnection;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLPeerUnverifiedException;
import javax.net.ssl.SSLSession;
import javax.net.ssl.SSLSocketFactory;
import javax.net.ssl.TrustManager;
import javax.net.ssl.X509TrustManager;

/**
 * An encrypted connection to one PC. A home PC has no public certificate and no fixed name or address, so it is
 * recognised by the fingerprint of its public key and by nothing else. Any other certificate is refused.
 */
final class Link {
    /** The ports install.ps1 may choose, in this order. */
    static final int[] PORTS = { 8088, 8098, 8108 };

    interface Signer { byte[] sign(byte[] text) throws Exception; }
    static final class Reply {
        int code;
        byte[] body = new byte[0];
        String text() { try { return new String(body, "UTF-8"); } catch (Exception e) { return ""; } }
    }
    /** Another PC answered, or someone is in between. */
    static final class WrongPc extends IOException { WrongPc() { super("This is not the PC you paired with"); } }
    private static final class WrongCertificate extends CertificateException { WrongCertificate() { super("Another certificate"); } }

    private String print;
    // Android reuses an open connection only if both of these are the same objects every time.
    private final SSLSocketFactory factory;
    private final HostnameVerifier verifier;

    /**
     * With null, the first certificate seen is the only one accepted for the life of this object. That is for
     * searching, which sends nothing secret, and for pairing, where the person compares a code that depends on it.
     */
    Link(String fingerprint) throws Exception {
        print = fingerprint;
        X509TrustManager trust = new X509TrustManager() {
            public void checkClientTrusted(X509Certificate[] chain, String type) throws CertificateException { throw new WrongCertificate(); }
            public void checkServerTrusted(X509Certificate[] chain, String type) throws CertificateException {
                if (chain == null || chain.length == 0) throw new WrongCertificate();
                check(chain[0]);
            }
            public X509Certificate[] getAcceptedIssuers() { return new X509Certificate[0]; }
        };
        SSLContext context = SSLContext.getInstance("TLS");
        context.init(null, new TrustManager[] { trust }, new SecureRandom());
        factory = context.getSocketFactory();
        verifier = new HostnameVerifier() {
            // The name means nothing here. The fingerprint is checked again instead.
            public boolean verify(String host, SSLSession session) {
                try {
                    check((X509Certificate) session.getPeerCertificates()[0]);
                    return true;
                } catch (Exception e) {
                    return false;
                }
            }
        };
    }

    private synchronized void check(X509Certificate cert) throws CertificateException {
        String seen;
        try {
            seen = hex(MessageDigest.getInstance("SHA-256").digest(cert.getPublicKey().getEncoded()));
        } catch (Exception e) {
            throw new WrongCertificate();
        }
        if (print == null) print = seen;
        if (!print.equals(seen)) throw new WrongCertificate();
    }

    synchronized String fingerprint() { return print; }

    /** A request signed with this phone's own key. */
    Reply signed(String base, String method, String path, String phone, Signer signer, int connect, int read) throws Exception {
        String time = String.valueOf(System.currentTimeMillis() / 1000), nonce = random(16);
        String sig = hex(signer.sign((method + "\n" + path + "\n" + phone + "\n" + time + "\n" + nonce).getBytes("UTF-8")));
        return send(base, method, path, new String[] { "X-Phone", phone, "X-Time", time, "X-Nonce", nonce, "X-Sig", sig }, connect, read);
    }

    /** headers: name, value, name, value. Secrets go there and never in the address, which Windows may log. */
    Reply send(String base, String method, String path, String[] headers, int connect, int read) throws Exception {
        HttpsURLConnection c = (HttpsURLConnection) new URL("https://" + base + path).openConnection(Proxy.NO_PROXY);
        boolean done = false;
        try {
            c.setSSLSocketFactory(factory);
            c.setHostnameVerifier(verifier);
            c.setInstanceFollowRedirects(false);
            c.setUseCaches(false);
            c.setConnectTimeout(Math.max(1, connect));   // 0 would mean no limit
            c.setReadTimeout(Math.max(1, read));
            c.setRequestMethod(method);
            for (int i = 0; i + 1 < headers.length; i += 2) c.setRequestProperty(headers[i], headers[i + 1]);
            if (method.equals("POST")) {
                c.setDoOutput(true);
                c.setFixedLengthStreamingMode(0);
                c.getOutputStream().close();
            }
            Reply r = new Reply();
            r.code = c.getResponseCode();
            r.body = read(r.code < 400 ? c.getInputStream() : c.getErrorStream());
            done = true;
            return r;
        } catch (IOException e) {
            if (e instanceof SSLPeerUnverifiedException) throw new WrongPc();
            for (Throwable t = e; t != null; t = t.getCause()) if (t instanceof WrongCertificate) throw new WrongPc();
            throw e;
        } finally {
            // Read to the end and not disconnected, the connection stays open for the next request.
            if (!done) c.disconnect();
        }
    }

    static byte[] read(InputStream in) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        if (in == null) return out.toByteArray();
        byte[] buf = new byte[16384];
        int n;
        while ((n = in.read(buf)) > 0) {
            out.write(buf, 0, n);
            if (out.size() > 8000000) throw new IOException("The reply is too long");
        }
        in.close();
        return out.toByteArray();
    }

    static String random(int bytes) {
        byte[] b = new byte[bytes];
        new SecureRandom().nextBytes(b);
        return hex(b);
    }

    static String hex(byte[] data) {
        StringBuilder out = new StringBuilder();
        for (byte b : data) out.append(String.format(Locale.US, "%02x", b & 0xff));
        return out.toString();
    }
}
