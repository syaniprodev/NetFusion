package com.netfusion.app;
import android.app.*; import android.content.DialogInterface; import android.os.Bundle; import android.view.View; import android.widget.*;
import java.io.*; import java.util.*;

public class MainActivity extends Activity {
    static final String SH = "sh /data/adb/modules/NetFusion/pimp/pimp.sh ";
    LinearLayout list; TextView status; boolean busy;

    @Override public void onCreate(Bundle b) {
        super.onCreate(b);
        ScrollView sv = new ScrollView(this); sv.setFitsSystemWindows(true);
        list = new LinearLayout(this); list.setOrientation(LinearLayout.VERTICAL);
        int p = (int) (16 * getResources().getDisplayMetrics().density); list.setPadding(p, p, p, p);
        sv.addView(list); setContentView(sv);
        run("state");
    }

    // run a pimp.sh command as root, then redraw from fresh state
    void run(final String args) {
        if (busy) return; busy = true;
        if (status != null) status.setText("Memproses...");
        new Thread() { public void run() {
            final String[] r = args.equals("state") ? new String[]{"0", ""} : su(SH + args);
            final String[] s = su(SH + "state");
            runOnUiThread(new Runnable() { public void run() {
                busy = false;
                draw(s);
                if (!r[0].equals("0")) status.setText("Gagal: " + r[1]);
                else if (s[0].equals("0")) status.setText(r[1].length() > 0 ? r[1] : "Siap");
            } });
        } }.start();
    }

    static String[] su(String cmd) {
        try {
            java.lang.Process p = new ProcessBuilder("su", "-c", cmd).redirectErrorStream(true).start();
            p.getOutputStream().close();
            BufferedReader in = new BufferedReader(new InputStreamReader(p.getInputStream()));
            StringBuilder o = new StringBuilder();
            for (String l; (l = in.readLine()) != null; ) o.append(l).append('\n');
            return new String[]{String.valueOf(p.waitFor()), o.toString().trim()};
        } catch (Exception e) { return new String[]{"1", e.getMessage()}; }
    }

    TextView text(String s, float size) {
        TextView t = new TextView(this); t.setText(s); t.setTextSize(size); t.setPadding(0, 12, 0, 4); list.addView(t); return t;
    }

    void button(String label, final Runnable r) {
        Button b = new Button(this); b.setText(label); b.setAllCaps(false);
        b.setOnClickListener(new View.OnClickListener() { public void onClick(View v) { r.run(); } });
        list.addView(b);
    }

    void pick(String title, final String[] items, final String cmd) {
        new AlertDialog.Builder(this).setTitle(title).setItems(items, new DialogInterface.OnClickListener() {
            public void onClick(DialogInterface d, int i) { run(cmd + " " + items[i]); }
        }).show();
    }

    void draw(String[] s) {
        list.removeAllViews();
        text("NetFusion", 28);
        status = text("", 14);
        if (!s[0].equals("0")) {
            status.setText("Tidak bisa baca modul. Beri izin root dan pastikan modul aktif.\n" + s[1]);
            button("Coba lagi", new Runnable() { public void run() { MainActivity.this.run("state"); } });
            return;
        }
        final Map<String, String> m = new HashMap<String, String>();
        for (String l : s[1].split("\n")) { int i = l.indexOf('='); if (i > 0) m.put(l.substring(0, i), l.substring(i + 1).trim()); }

        text("Network", 20);
        button("Preset: " + m.get("preset"), new Runnable() { public void run() {
            pick("Preset", new String[]{"default", "game", "streaming", "download", "social", "outdoor"}, "preset"); } });
        button("TCP: " + m.get("tcp_cur"), new Runnable() { public void run() {
            pick("TCP congestion", m.get("tcp_list").split("\\s+"), "tcp"); } });
        button("DNS: " + m.get("dns_live"), new Runnable() { public void run() {
            pick("Private DNS", new String[]{"default", "dns.google", "one.one.one.one", "dns.quad9.net", "dns.adguard-dns.com"}, "dns"); } });

        text("Tweaks", 20);
        try {
            BufferedReader in = new BufferedReader(new InputStreamReader(getAssets().open("toggles.tsv"), "UTF-8"));
            for (String l; (l = in.readLine()) != null; ) {
                final String[] f = l.split("\t", -1);
                Switch w = new Switch(this); w.setText(f[1]); w.setTextSize(16); w.setPadding(0, 24, 0, 0);
                w.setChecked("on".equals(m.get("t." + f[0])));
                w.setOnCheckedChangeListener(new CompoundButton.OnCheckedChangeListener() {
                    public void onCheckedChanged(CompoundButton c, boolean on) { MainActivity.this.run("toggle " + f[0] + (on ? " on" : " off")); }
                });
                list.addView(w);
                text(f[2], 12).setPadding(0, 0, 0, 0);
            }
            in.close();
        } catch (IOException e) { status.setText(e.getMessage()); }
    }
}
