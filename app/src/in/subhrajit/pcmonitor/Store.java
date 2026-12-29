package in.subhrajit.pcmonitor;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyProperties;
import android.security.keystore.KeyProtection;
import android.util.Base64;
import java.security.KeyStore;
import java.util.Arrays;
import java.util.Collections;
import javax.crypto.Mac;
import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;
import org.json.JSONArray;
import org.json.JSONObject;

/** What this phone remembers about its PC: the certificate fingerprint, and its own key, kept by Android. */
final class Store {
    static final class Phone { String id, print; int port; SecretKey key; }
    private static Phone cached;

    private static SharedPreferences prefs(Context c) { return Pc.prefs(c); }

    /** Null if this phone has no key of its own yet. key is null if Android has lost it. */
    static synchronized Phone phone(Context c) {
        if (cached != null) return cached;
        SharedPreferences p = prefs(c);
        if (!p.contains("phoneId")) return null;
        Phone x = new Phone();
        x.id = p.getString("phoneId", "");
        x.print = p.getString("pcPrint", "");
        x.port = p.getInt("pcPort", Link.PORTS[0]);
        String plain = p.getString("phoneKey", "");
        if (plain.length() > 0) x.key = new SecretKeySpec(Base64.decode(plain, Base64.NO_WRAP), "HmacSHA256");
        else try {
            x.key = (SecretKey) keys().getKey(alias(x.id), null);
        } catch (Exception e) {
            android.util.Log.w("PCMonitor", "Key storage failed", e);
            return x;   // may be a passing fault, so ask again next time
        }
        return cached = x;
    }

    /** Saves this phone's key and forgets the old shared one. Nothing is lost if Android's key storage fails. */
    static synchronized void save(Context c, String id, byte[] key, String print, int port) {
        String problem = "";
        try {
            KeyStore keys = keys();
            keys.setEntry(alias(id), new KeyStore.SecretKeyEntry(new SecretKeySpec(key, "HmacSHA256")),
                    new KeyProtection.Builder(KeyProperties.PURPOSE_SIGN).setDigests(KeyProperties.DIGEST_SHA256).build());
            // Some phones accept a key and then sign wrongly or not at all.
            byte[] text = "check".getBytes("UTF-8");
            if (!Arrays.equals(signer((SecretKey) keys.getKey(alias(id), null)).sign(text), Pair.signer(key).sign(text))) throw new Exception("the stored key gave a wrong signature");
        } catch (Exception e) {
            problem = e.getClass().getSimpleName() + ": " + e.getMessage();
        }
        SharedPreferences.Editor e = prefs(c).edit().putString("phoneId", id).putString("pcPrint", print).putInt("pcPort", port)
                .putString("keyProblem", problem).remove("oldKey").remove("moveId").remove("moveKey").remove("moveState").remove("moveWhy")
                .putString("profiles", hostsOnly(prefs(c).getString("profiles", "[]")));
        if (problem.length() > 0) e.putString("phoneKey", Base64.encodeToString(key, Base64.NO_WRAP)); else e.remove("phoneKey");
        e.commit();
        cached = null;
        try {
            for (String a : Collections.list(keys().aliases())) if (a.startsWith("pc-") && !a.equals(alias(id))) keys().deleteEntry(a);
        } catch (Exception x) { /* an unused key left behind does no harm */ }
    }

    static synchronized void port(Context c, int port) {
        if (cached != null) cached.port = port;
        prefs(c).edit().putInt("pcPort", port).apply();
    }

    static synchronized void forget(Context c) {
        Phone x = phone(c);
        cached = null;
        prefs(c).edit().remove("phoneId").remove("pcPrint").remove("pcPort").remove("phoneKey").remove("keyProblem").remove("oldKey")
                .remove("moveId").remove("moveKey").remove("moveState").remove("moveWhy").putString("profiles", "[]").commit();
        try { if (x != null) keys().deleteEntry(alias(x.id)); } catch (Exception e) { /* already gone */ }
    }

    /** The key that phones shared before 16.5, or null. Only used until this phone has its own. */
    static synchronized String old(Context c) {
        SharedPreferences p = prefs(c);
        if (p.contains("phoneId")) return null;
        String k = p.getString("oldKey", "");
        if (k.length() == 0) try {
            // 16.1 left it here for the widget.
            JSONArray list = new JSONArray(p.getString("profiles", "[]"));
            for (int i = 0; i < list.length() && k.length() == 0; i++) k = list.getJSONObject(i).optString("key").trim();
            if (k.length() > 0) adopt(c, k);
        } catch (Exception e) { /* nothing usable */ }
        return k.matches("[A-Za-z0-9_-]{12,64}") ? k : null;
    }

    static synchronized boolean adopt(Context c, String key) {
        if (prefs(c).contains("phoneId")) return true;
        return key.trim().matches("[A-Za-z0-9_-]{12,64}") && prefs(c).edit().putString("oldKey", key.trim()).commit();
    }

    /** The id and key this phone offers when it moves. Kept, so the same ones are sent again after a lost reply. */
    static synchronized String[] offer(Context c) {
        SharedPreferences p = prefs(c);
        if (!p.contains("moveId")) {
            byte[] key = new byte[32];
            new java.security.SecureRandom().nextBytes(key);
            p.edit().putString("moveId", Link.random(8)).putString("moveKey", Base64.encodeToString(key, Base64.NO_WRAP)).commit();
        }
        return new String[] { p.getString("moveId", ""), p.getString("moveKey", "") };
    }

    /** For the screen: {"state":"on"|"old"|"none","move":..,"why":..,"key":"android"|"app"}. Never holds a key. */
    static String describe(Context c) {
        SharedPreferences p = prefs(c);
        try {
            JSONObject o = new JSONObject();
            Phone x = phone(c);
            o.put("state", x != null ? "on" : old(c) != null ? "old" : "none");
            o.put("move", p.getString("moveState", ""));
            o.put("why", x != null ? p.getString("keyProblem", "") : p.getString("moveWhy", ""));
            o.put("key", p.contains("phoneKey") ? "app" : "android");
            return o.toString();
        } catch (Exception e) {
            return "{}";
        }
    }

    static Link.Signer signer(final SecretKey key) {
        return new Link.Signer() { public byte[] sign(byte[] text) throws Exception {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(key);
            return mac.doFinal(text);
        } };
    }

    static String hostsOnly(String profiles) {
        JSONArray out = new JSONArray();
        try {
            JSONArray in = new JSONArray(profiles);
            for (int i = 0; i < in.length(); i++) out.put(new JSONObject().put("host", in.getJSONObject(i).optString("host")));
        } catch (Exception e) { /* start with an empty list */ }
        return out.toString();
    }

    private static String alias(String id) { return "pc-" + id; }
    private static KeyStore keys() throws Exception {
        KeyStore k = KeyStore.getInstance("AndroidKeyStore");
        k.load(null);
        return k;
    }
}
