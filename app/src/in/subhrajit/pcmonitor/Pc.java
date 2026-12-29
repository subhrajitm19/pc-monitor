package in.subhrajit.pcmonitor;

import android.content.Context;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONObject;

/** What the widget and the background check share: the saved profiles and the helper's summary. */
final class Pc {
    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("pc", Context.MODE_PRIVATE); }

    /** Tries each saved profile in turn. On failure the result holds only "problem", saying why. */
    static JSONObject summary(Context context) {
        String problem = "Asleep, off or out of reach";
        boolean keyed = false;
        try {
            JSONArray profiles = new JSONArray(prefs(context).getString("profiles", "[]"));
            keyed = Store.phone(context) != null || Store.old(context) != null;
            for (int i = 0; keyed && i < profiles.length(); i++) {
                String host = profiles.getJSONObject(i).optString("host");
                if (host.length() == 0) continue;
                Link.Reply r = Net.request(context, "GET", host, "/summary");
                if (r.code == 200) return new JSONObject(r.text());
                if (r.code == 401) problem = "Open the app to reconnect this phone";
                if (r.code == Net.WRONG_PC) problem = "Another PC answered. Open the app";
                if (r.code == Net.NOT_ENCRYPTED) problem = "Encrypted connection failed. Open the app";
            }
        } catch (Exception e) {
            android.util.Log.w("PCMonitor", "Bad saved profiles", e);
        }
        if (!keyed) problem = "Open the app and tap Find my PC";
        try {
            return new JSONObject().put("problem", problem);
        } catch (org.json.JSONException e) {
            throw new IllegalStateException(e);
        }
    }
}
