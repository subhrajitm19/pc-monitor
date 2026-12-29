package in.subhrajit.pcmonitor;

import java.math.BigInteger;

/** Runs the app's own Link, Pair and Scan classes from the command line. Test use only. */
public final class Phone {
    static volatile boolean matched, stopped;

    private static byte[] unhex(String s) {
        byte[] out = new byte[s.length() / 2], raw = new BigInteger("1" + s, 16).toByteArray();
        System.arraycopy(raw, raw.length - out.length, out, 0, out.length);
        return out;
    }
    private static String show(Pair.Result r) {
        return "{\"state\":\"" + r.state + "\",\"why\":\"" + r.why.replaceAll("[\"\\\\\n]", " ") + "\",\"id\":\"" + r.id + "\",\"print\":\"" + r.print + "\",\"port\":" + r.port
                + ",\"key\":\"" + (r.key == null ? "" : Link.hex(r.key)) + "\",\"ts\":\"" + r.ts + "\",\"lan\":\"" + r.lan + "\"}";
    }

    public static void main(final String[] a) throws Exception {
        if (a[0].equals("pair")) {
            // Lines on standard input stand for the person's taps.
            Thread taps = new Thread(new Runnable() { public void run() {
                java.util.Scanner in = new java.util.Scanner(System.in);
                while (in.hasNextLine()) { String s = in.nextLine(); if (s.equals("match")) matched = true; if (s.equals("cancel")) stopped = true; }
            } });
            taps.setDaemon(true);
            taps.start();
            System.out.println("RESULT " + show(Pair.run(a[1], Pair.name(a[2]), new Pair.Screen() {
                public void code(String code) { System.out.println("CODE " + code); }
                public boolean confirmed() { return matched; }
                public boolean cancelled() { return stopped; }
            })));
        } else if (a[0].equals("move")) {
            System.out.println("RESULT " + show(Pair.move(a[1], a[2], a[3], unhex(a[4]), Pair.name(a[5]))));
        } else if (a[0].equals("find")) {
            System.out.println("RESULT " + Scan.find(Scan.localAddress(), null, false));
        } else if (a[0].equals("oldidentify")) {
            System.out.println("RESULT " + Scan.identify(a[1], a[2]));
        } else if (a[0].equals("identify")) {
            System.out.println("RESULT " + Scan.identify(a[1], a[2], Integer.parseInt(a[3]), a[4], Pair.signer(unhex(a[5]))));
        } else {
            // request base print id key method path [times]
            Link link = new Link(a[2]);
            StringBuilder out = new StringBuilder();
            for (int i = 0; i < (a.length > 7 ? Integer.parseInt(a[7]) : 1); i++) {
                try { out.append(link.signed(a[1], a[5], a[6], a[3], Pair.signer(unhex(a[4])), 3000, 6000).code).append(' '); }
                catch (Link.WrongPc e) { out.append("wrong "); }
            }
            System.out.println("RESULT " + out.toString().trim());
        }
        System.exit(0);
    }
}
