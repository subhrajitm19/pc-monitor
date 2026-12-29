package in.subhrajit.pcmonitor;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.util.Base64;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.webkit.ValueCallback;
import android.webkit.JavascriptInterface;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.app.job.JobInfo;
import android.app.job.JobScheduler;
import android.content.ComponentName;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkRequest;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class MainActivity extends Activity {
    private WebView web;
    private volatile int textZoom = 100;
    private int keyboardHigh;
    private volatile boolean matched, stopped;
    private Net.Watcher watcher;
    private volatile long alert;   // from a tapped notification, until the page has opened it
    private ConnectivityManager.NetworkCallback networks;
    // One request that waits for a dead connection must not hold up the next, so there is no fixed number of threads.
    private final ExecutorService pool = Executors.newCachedThreadPool();

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        // Not again when Android opens the app from the list of recent apps, or after it was rebuilt.
        if (state == null && (getIntent().getFlags() & android.content.Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0) alert = getIntent().getLongExtra("alert", 0);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        web = new WebView(this);
        web.setBackgroundColor(0xFF0E1218);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        // Only the bundled page is ever shown; block all navigation.
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView v, String u) { return true; }
        });
        textZoom = s.getTextZoom();
        web.addJavascriptInterface(new Bridge(), "Native");
        // Android 15+ draws edge-to-edge: keep content clear of system bars and the keyboard.
        FrameLayout root = new FrameLayout(this);
        root.addView(web);
        root.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
            @Override public WindowInsets onApplyWindowInsets(View v, WindowInsets i) {
                v.setPadding(i.getSystemWindowInsetLeft(), i.getSystemWindowInsetTop(),
                        i.getSystemWindowInsetRight(), i.getSystemWindowInsetBottom());
                keyboard(i.getSystemWindowInsetBottom() - i.getStableInsetBottom());
                return i.consumeSystemWindowInsets();
            }
        });
        setContentView(root);
        Net.watcher = watcher = new Net.Watcher() {
            public void changed() {
                runOnUiThread(new Runnable() {
                    public void run() { if (web != null) web.evaluateJavascript("onSecure()", null); }
                });
            }
        };
        web.loadUrl("file:///android_asset/index.html");
        registerBack();
    }

    // The app was open already.
    @Override protected void onNewIntent(android.content.Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        alert = intent.getLongExtra("alert", 0);
        if (alert > 0) web.evaluateJavascript("window.onAlert&&onAlert(Native.opened())", null);
    }

    @Override protected void onPause() {
        super.onPause();
        unwatchNetworks();
        web.onPause();
        web.pauseTimers();
        sendBroadcast(new android.content.Intent(this, Widget.class).setAction(Widget.REFRESH));
    }
    @Override protected void onResume() {
        super.onResume();
        web.onResume();
        web.resumeTimers();
        // The page may still be loading, and then it connects by itself.
        web.evaluateJavascript("window.onWake&&onWake()", null);
        watchNetworks();
    }

    // Tells the page when Wi-Fi, mobile data or a VPN comes or goes, so that it asks again at once instead of waiting.
    private void watchNetworks() {
        if (networks != null) return;
        networks = new ConnectivityManager.NetworkCallback() {
            @Override public void onAvailable(Network n) { tell(); }
            @Override public void onLost(Network n) { tell(); }
            private void tell() {
                runOnUiThread(new Runnable() {
                    public void run() { if (web != null) web.evaluateJavascript("window.onNet&&onNet()", null); }
                });
            }
        };
        try {
            NetworkRequest any = new NetworkRequest.Builder().removeCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN).build();
            ((ConnectivityManager) getSystemService(CONNECTIVITY_SERVICE)).registerNetworkCallback(any, networks);
        } catch (RuntimeException e) {
            networks = null;
            android.util.Log.w("PCMonitor", "Networks cannot be watched", e);
        }
    }

    private void unwatchNetworks() {
        if (networks == null) return;
        try { ((ConnectivityManager) getSystemService(CONNECTIVITY_SERVICE)).unregisterNetworkCallback(networks); } catch (RuntimeException e) { /* already gone */ }
        networks = null;
    }

    @Override protected void onDestroy() { if (Net.watcher == watcher) Net.watcher = null; pool.shutdownNow(); web.destroy(); web = null; super.onDestroy(); }

    @Override public void onBackPressed() { handleBack(); }

    // Android 16 no longer calls onBackPressed for apps that target it. The new callback
    // is registered by reflection because the build SDK here predates that class.
    private void registerBack() {
        if (Build.VERSION.SDK_INT < 33) return;
        try {
            Class<?> type = Class.forName("android.window.OnBackInvokedCallback");
            Object callback = Proxy.newProxyInstance(type.getClassLoader(), new Class<?>[]{type}, new InvocationHandler() {
                @Override public Object invoke(Object self, Method m, Object[] a) {
                    if (m.getName().equals("onBackInvoked")) handleBack();
                    if (m.getName().equals("hashCode")) return System.identityHashCode(self);
                    if (m.getName().equals("equals")) return self == a[0];
                    if (m.getName().equals("toString")) return "BackCallback";
                    return null;
                }
            });
            Object dispatcher = Activity.class.getMethod("getOnBackInvokedDispatcher").invoke(this);
            Class.forName("android.window.OnBackInvokedDispatcher")
                    .getMethod("registerOnBackInvokedCallback", int.class, type)
                    .invoke(dispatcher, 0, callback);
        } catch (Exception e) {
            android.util.Log.w("PCMonitor", "Back callback unavailable", e);
        }
    }

    private void handleBack() {
        web.evaluateJavascript("onBack()", new ValueCallback<String>() {
            @Override public void onReceiveValue(String handled) {
                if (!"true".equals(handled)) finish();
            }
        });
    }

    // The page picks its layout by the size of the screen, not by what an open keyboard leaves of it.
    private void keyboard(int pixels) {
        int high = Math.max(0, Math.round(pixels / getResources().getDisplayMetrics().density));
        if (high == keyboardHigh) return;
        keyboardHigh = high;
        web.evaluateJavascript("window.onKeyboard&&onKeyboard(" + high + ")", null);
    }

    private class Bridge {
        // The size of the text that was chosen in the Android settings: 1 is normal.
        @JavascriptInterface public String textScale() { return String.valueOf(textZoom / 100.0); }

        @JavascriptInterface public void keepAwake(final boolean on) {
            runOnUiThread(new Runnable() {
                public void run() {
                    if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                    else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                }
            });
        }

        // The alert whose notification was tapped, once. 0 when there is none.
        @JavascriptInterface public String opened() { long id = alert; alert = 0; return String.valueOf(id); }

        // The next requests open new connections. An open one may be dead without this phone knowing.
        @JavascriptInterface public void fresh() { Net.fresh(); }

        @JavascriptInterface public void fetch(final String tag, final String host, final String path) {
            request("GET", tag, host, path);
        }

        @JavascriptInterface public void post(final String tag, final String host, final String path) {
            request("POST", tag, host, path);
        }

        // Looks for PCs on the Wi-Fi network and hands the list to the page.
        @JavascriptInterface public void scan() { scan(false); }

        // The same for the PC this phone already knows, when its address may have changed.
        @JavascriptInterface public void seek() { scan(true); }

        private void scan(final boolean quick) {
            new Thread(new Runnable() {
                public void run() {
                    String result = "null";
                    try {
                        result = Scan.find(Scan.localAddress(), Scan.tailscaleAddress(), quick);
                    } catch (Exception e) {
                        android.util.Log.w("PCMonitor", "Scan failed", e);
                    }
                    final String js = "onScan('" + Base64.encodeToString(result.getBytes(), Base64.NO_WRAP) + "')";
                    runOnUiThread(new Runnable() {
                        public void run() { if (web != null) web.evaluateJavascript(js, null); }
                    });
                }
            }).start();
        }

        @JavascriptInterface public void openTailscale() {
            runOnUiThread(new Runnable() {
                public void run() {
                    android.content.Intent open = getPackageManager().getLaunchIntentForPackage("com.tailscale.ipn");
                    if (open != null) startActivity(open);
                    else android.widget.Toast.makeText(MainActivity.this, "Tailscale is not installed", android.widget.Toast.LENGTH_LONG).show();
                }
            });
        }

        @JavascriptInterface public boolean tailscaleOn() {
            try { return Scan.tailscaleAddress() != null; } catch (Exception e) { return false; }
        }

        // Which of these addresses is the PC this phone is already paired with?
        @JavascriptInterface public void identify(final String hosts, final String who) {
            new Thread(new Runnable() {
                public void run() {
                    StringBuilder out = new StringBuilder();
                    int tried = 0;
                    for (String host : hosts.split(",")) {
                        if (!host.matches("[A-Za-z0-9.-]{1,64}") || ++tried > 12) continue;
                        out.append(out.length() > 0 ? "," : "").append("{\"host\":\"" + host + "\",\"state\":\"" + Net.identify(MainActivity.this, host) + "\"}");
                    }
                    send("onIdentify", "{\"who\":\"" + who.replaceAll("[^a-z]", "") + "\",\"list\":[" + out + "]}");
                }
            }).start();
        }

        // Pairs with a PC. The key is saved here and never reaches the page.
        @JavascriptInterface public void pair(final String host) {
            if (!host.matches("[A-Za-z0-9.-]{1,64}")) { send("onPair", "{\"state\":\"fail\"}"); return; }
            matched = stopped = false;
            new Thread(new Runnable() {
                public void run() {
                    Pair.Result r = Pair.run(host, Pair.name(Build.MODEL), new Pair.Screen() {
                        public void code(String code) { send("onPair", "{\"state\":\"code\",\"code\":\"" + code + "\"}"); }
                        public boolean confirmed() { return matched; }
                        public boolean cancelled() { return stopped; }
                    });
                    // Pairing again with the same PC replaces this phone's old entry there. Another PC refuses this harmlessly.
                    if (r.state.equals("ok") && Store.phone(MainActivity.this) != null) Net.request(MainActivity.this, "POST", host, "/forget");
                    if (r.state.equals("ok")) Store.save(MainActivity.this, r.id, r.key, r.print, r.port);
                    org.json.JSONObject o = new org.json.JSONObject();
                    try { o.put("state", r.state).put("why", r.why).put("ts", r.ts).put("lan", r.lan); } catch (org.json.JSONException e) { /* plain text only */ }
                    send("onPair", o.toString());
                }
            }).start();
        }
        @JavascriptInterface public void pairConfirm() { matched = true; }
        @JavascriptInterface public void pairCancel() { stopped = true; }

        // Takes over the key that versions before 16.5 kept in the page. True means the page can erase it.
        @JavascriptInterface public boolean adopt(String key) { return Store.adopt(MainActivity.this, key); }

        @JavascriptInterface public String secure() { return Store.describe(MainActivity.this); }

        // Asks the PC to remove this phone, then erases the key here whether or not the PC could be reached.
        @JavascriptInterface public void forget(final String hosts) {
            new Thread(new Runnable() {
                public void run() {
                    boolean told = false;
                    if (Store.phone(MainActivity.this) != null)
                        for (String host : hosts.split(",")) if (!told && host.matches("[A-Za-z0-9.-]{1,64}")) told = Net.request(MainActivity.this, "POST", host, "/forget").code == 200;
                    Store.forget(MainActivity.this);
                    send("onForget", "{\"told\":" + told + "}");
                }
            }).start();
        }

        private void send(final String function, String json) {
            final String js = function + "('" + Base64.encodeToString(json.getBytes(), Base64.NO_WRAP) + "')";
            runOnUiThread(new Runnable() {
                public void run() { if (web != null) web.evaluateJavascript(js, null); }
            });
        }

        // Saves the profiles for the widget, and checks for new events about every 15 minutes if asked to.
        @JavascriptInterface public void setup(final boolean notify, final String profiles) {
            runOnUiThread(new Runnable() {
                public void run() {
                    android.content.SharedPreferences p = Pc.prefs(MainActivity.this);
                    Store.old(MainActivity.this);   // before the list that 16.1 kept the key in is replaced
                    p.edit().putString("profiles", Store.hostsOnly(profiles)).apply();
                    JobScheduler jobs = (JobScheduler) getSystemService(JOB_SCHEDULER_SERVICE);
                    if (!notify) {
                        jobs.cancel(1);
                        p.edit().remove("seen").apply();
                        return;
                    }
                    if (!p.contains("seen")) p.edit().putLong("seen", System.currentTimeMillis() / 1000).apply();
                    if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission("android.permission.POST_NOTIFICATIONS") != 0) {
                        requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"}, 1);
                    }
                    // Rescheduling would restart the 15 minute wait, so leave a pending job alone.
                    for (JobInfo job : jobs.getAllPendingJobs()) if (job.getId() == 1) return;
                    jobs.schedule(new JobInfo.Builder(1, new ComponentName(MainActivity.this, NotifyJob.class))
                            .setPeriodic(15 * 60 * 1000L)
                            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                            .setPersisted(true).build());
                }
            });
        }

        private void request(final String method, final String tag, final String host, final String path) {
            pool.execute(new Runnable() {
                public void run() {
                    Link.Reply r = Net.request(MainActivity.this, method, host, path);
                    final String js = "onData('" + tag.replaceAll("[^a-z0-9:]", "") + "'," + r.code + ",'" + Base64.encodeToString(r.body, Base64.NO_WRAP) + "')";
                    runOnUiThread(new Runnable() {
                        public void run() { if (web != null) web.evaluateJavascript(js, null); }
                    });
                }
            });
        }
    }
}
