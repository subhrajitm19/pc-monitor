package in.subhrajit.pcmonitor;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.widget.RemoteViews;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import org.json.JSONObject;

/** Home screen widget: the latest reading. */
public class Widget extends AppWidgetProvider {
    static final String REFRESH = "in.subhrajit.pcmonitor.REFRESH";

    @Override public void onReceive(final Context context, Intent intent) {
        String action = intent.getAction();
        if (!REFRESH.equals(action) && !AppWidgetManager.ACTION_APPWIDGET_UPDATE.equals(action)) {
            super.onReceive(context, intent);
            return;
        }
        if (!exists(context)) return;
        final PendingResult result = goAsync();
        new Thread(new Runnable() {
            public void run() {
                try {
                    show(context, Pc.summary(context));
                } finally {
                    result.finish();
                }
            }
        }).start();
    }

    static boolean exists(Context c) {
        return AppWidgetManager.getInstance(c).getAppWidgetIds(new ComponentName(c, Widget.class)).length > 0;
    }

    static void show(Context c, JSONObject s) {
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.widget);
        String time = new SimpleDateFormat("h:mm a", Locale.getDefault()).format(new Date());
        v.setTextViewText(R.id.refresh, time + "  ↻");
        if (s.has("problem")) {
            v.setTextViewText(R.id.cpu, "No reading");
            v.setTextViewText(R.id.gpu, s.optString("problem"));
            v.setTextViewText(R.id.ram, "");
        } else {
            JSONObject r = s.optJSONObject("sample");
            if (r == null) r = new JSONObject();
            v.setTextViewText(R.id.cpu, "Processor  " + number(r, "cpu", "%") + "  ·  " + number(r, "cpuTemp", "°C"));
            v.setTextViewText(R.id.gpu, "Graphics  " + number(r, "gpu", "%") + "  ·  " + number(r, "gpuTemp", "°C"));
            v.setTextViewText(R.id.ram, "Memory  " + number(r, "ram", "%"));
        }
        int immutable = 0x04000000;
        v.setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(c, 0, new Intent(c, MainActivity.class), immutable));
        v.setOnClickPendingIntent(R.id.refresh, PendingIntent.getBroadcast(c, 1, new Intent(c, Widget.class).setAction(REFRESH), immutable));
        AppWidgetManager.getInstance(c).updateAppWidget(new ComponentName(c, Widget.class), v);
    }

    private static String number(JSONObject r, String key, String unit) {
        return r.isNull(key) ? "–" : Math.round(r.optDouble(key)) + unit;
    }
}
