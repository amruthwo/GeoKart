package io.github.amruthwo.geokart;

import android.content.Context;
import android.net.wifi.SoftApConfiguration;
import android.net.wifi.WifiConfiguration;
import android.net.wifi.WifiManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;

/** A hotspot for playing where there's no Wi-Fi. It has no internet, and it stops when the game closes. */
public final class Hotspot {
	private static WifiManager.LocalOnlyHotspotReservation held;
	private static String status = "off";   // off, starting, on, or a reason it failed
	private static String name = "";
	private static String password = "";

	private Hotspot() {}

	public static void start(final Context context) {
		if (held != null || status.equals("starting")) return;
		status = "starting";
		new Handler(Looper.getMainLooper()).post(new Runnable() {
			@Override public void run() {
				try {
					WifiManager wifi = (WifiManager) context.getApplicationContext().getSystemService(Context.WIFI_SERVICE);
					wifi.startLocalOnlyHotspot(new Watcher(), new Handler(Looper.getMainLooper()));
				} catch (SecurityException e) {
					status = "denied";
				} catch (RuntimeException e) {
					status = "failed";
				}
			}
		});
	}

	public static void stop() {
		if (held != null) held.close();
		held = null;
		status = "off";
		name = "";
		password = "";
	}

	public static String status() { return status; }
	public static String name() { return name; }
	public static String password() { return password; }

	private static final class Watcher extends WifiManager.LocalOnlyHotspotCallback {
		@Override public void onStarted(WifiManager.LocalOnlyHotspotReservation reservation) {
			held = reservation;
			if (Build.VERSION.SDK_INT >= 30) {
				SoftApConfiguration c = reservation.getSoftApConfiguration();
				name = c.getSsid();
				password = c.getPassphrase();
			} else {
				WifiConfiguration c = reservation.getWifiConfiguration();
				name = c.SSID;
				password = c.preSharedKey;
			}
			if (name == null) name = "";
			if (password == null) password = "";
			status = "on";
		}

		@Override public void onStopped() {
			held = null;
			status = "off";
		}

		@Override public void onFailed(int reason) {
			held = null;
			status = reason == ERROR_INCOMPATIBLE_MODE ? "busy" : "failed";
		}
	}
}
