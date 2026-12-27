package io.github.amruthwo.geokart;

import android.content.Context;
import android.net.wifi.SoftApConfiguration;
import android.net.wifi.WifiConfiguration;
import android.net.wifi.WifiManager;
import android.net.wifi.WifiSsid;
import android.net.wifi.p2p.WifiP2pConfig;
import android.net.wifi.p2p.WifiP2pManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import java.nio.charset.StandardCharsets;

/**
 * A hotspot for playing where there's no Wi-Fi. It has no internet, and it stops when the game closes.
 * Android 16 lets a game choose the name and password, but Samsung phones say yes and then use their own, so they start with the next way. From
 * Android 10, Wi-Fi Direct lets us choose too, though Wi-Fi has to be on and the name has to begin with
 * DIRECT-xx. Anything older makes up both.
 */
public final class Hotspot {
	private static WifiManager.LocalOnlyHotspotReservation held;
	private static WifiP2pManager direct;
	private static WifiP2pManager.Channel channel;
	private static volatile String status = "off";   // off, starting, on, or a reason it failed
	private static volatile String name = "";
	private static volatile String password = "";
	private static int turn;                         // so an answer to an old request is ignored

	private Hotspot() {}

	public static void start(final Context context, final String wantName, final String wantPassword) {
		if (status.equals("on") || status.equals("starting")) return;
		status = "starting";
		final int mine = ++turn;
		main().post(new Runnable() {
			@Override public void run() {
				boolean ignoresNames = "samsung".equalsIgnoreCase(Build.MANUFACTURER) && wifi(context).isWifiEnabled();
				if (Build.VERSION.SDK_INT >= 36 && !ignoresNames) named(context, wantName, wantPassword, mine);
				else direct(context, wantName, wantPassword, mine);
			}
		});
	}

	public static void stop() {
		turn++;
		status = "off";
		name = "";
		password = "";
		main().post(new Runnable() {
			@Override public void run() {
				if (held != null) held.close();
				held = null;
				if (channel != null) {
					direct.removeGroup(channel, null);
					if (Build.VERSION.SDK_INT >= 27) channel.close();
				}
				channel = null;
			}
		});
	}

	public static String status() { return status; }
	public static String name() { return name; }
	public static String password() { return password; }

	private static Handler main() { return new Handler(Looper.getMainLooper()); }

	private static WifiManager wifi(Context context) {
		return (WifiManager) context.getApplicationContext().getSystemService(Context.WIFI_SERVICE);
	}

	private static void named(final Context context, final String wantName, final String wantPassword, final int mine) {
		try {
			SoftApConfiguration config = new SoftApConfiguration.Builder()
				.setWifiSsid(WifiSsid.fromBytes(wantName.getBytes(StandardCharsets.UTF_8)))
				.setPassphrase(wantPassword, SoftApConfiguration.SECURITY_TYPE_WPA2_PSK)
				.build();
			wifi(context).startLocalOnlyHotspotWithConfiguration(config, context.getMainExecutor(), new Watcher(mine) {
				@Override public void onStarted(WifiManager.LocalOnlyHotspotReservation reservation) {
					String got = reservation.getSoftApConfiguration().getSsid();
					if (mine != turn || wantName.equals(got) || !wifi(context).isWifiEnabled()) {
						super.onStarted(reservation);
						return;
					}
					Log.i("GeoKart", "asked for " + wantName + " and got " + got);
					reservation.close();
					// Android needs a moment to put the first one away.
					main().postDelayed(new Runnable() {
						@Override public void run() {
							if (mine == turn) direct(context, wantName, wantPassword, mine);
						}
					}, 1500);
				}
				@Override public void onFailed(int reason) {
					Log.i("GeoKart", "no hotspot with our own name: reason " + reason);
					if (mine == turn) direct(context, wantName, wantPassword, mine);
				}
			});
		} catch (RuntimeException | LinkageError e) {
			Log.i("GeoKart", "no hotspot with our own name", e);
			direct(context, wantName, wantPassword, mine);
		}
	}

	private static void direct(final Context context, final String wantName, final String wantPassword, final int mine) {
		direct = (WifiP2pManager) context.getApplicationContext().getSystemService(Context.WIFI_P2P_SERVICE);
		if (Build.VERSION.SDK_INT < 29 || direct == null) {
			plain(context, mine);
			return;
		}
		try {
			channel = direct.initialize(context.getApplicationContext(), Looper.getMainLooper(), null);
			if (channel == null) {
				plain(context, mine);
				return;
			}
			final String full = "DIRECT-GK-" + wantName;
			final WifiP2pConfig config = new WifiP2pConfig.Builder().setNetworkName(full).setPassphrase(wantPassword).build();
			final WifiP2pManager.ActionListener made = new WifiP2pManager.ActionListener() {
				@Override public void onSuccess() {
					if (mine != turn) return;
					name = full;
					password = wantPassword;
					status = "on";
				}
				@Override public void onFailure(int reason) {
					Log.i("GeoKart", "no Wi-Fi Direct: reason " + reason);
					if (mine == turn) plain(context, mine);
				}
			};
			// A group left over from before would be in the way.
			direct.removeGroup(channel, new WifiP2pManager.ActionListener() {
				@Override public void onSuccess() { create(); }
				@Override public void onFailure(int reason) { create(); }
				private void create() {
					if (mine != turn) return;
					try {
						direct.createGroup(channel, config, made);
					} catch (RuntimeException e) {
						plain(context, mine);
					}
				}
			});
		} catch (RuntimeException e) {
			plain(context, mine);
		}
	}

	private static void plain(Context context, int mine) {
		try {
			wifi(context).startLocalOnlyHotspot(new Watcher(mine), main());
		} catch (SecurityException e) {
			status = "denied";
		} catch (RuntimeException e) {
			status = "failed";
		}
	}

	private static class Watcher extends WifiManager.LocalOnlyHotspotCallback {
		private final int mine;

		Watcher(int mine) { this.mine = mine; }

		@Override public void onStarted(WifiManager.LocalOnlyHotspotReservation reservation) {
			if (mine != turn) {
				reservation.close();
				return;
			}
			held = reservation;
			String n;
			String p;
			if (Build.VERSION.SDK_INT >= 30) {
				SoftApConfiguration c = reservation.getSoftApConfiguration();
				n = c.getSsid();
				p = c.getPassphrase();
			} else {
				WifiConfiguration c = reservation.getWifiConfiguration();
				n = c.SSID;
				p = c.preSharedKey;
			}
			name = n == null ? "" : n;
			password = p == null ? "" : p;
			status = "on";
		}

		@Override public void onStopped() {
			if (mine != turn) return;
			held = null;
			status = "off";
		}

		@Override public void onFailed(int reason) {
			if (mine != turn) return;
			status = reason == ERROR_INCOMPATIBLE_MODE ? "busy" : "failed";
		}
	}
}
