package io.github.amruthwo.geokart;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import java.io.File;

/** Links that open the game, and Android's list of apps to send a message with. */
public final class Links {
	private Links() {}

	/** The link the game was opened with, once. */
	public static String take(Activity activity) {
		Intent intent = activity.getIntent();
		if (intent == null || !Intent.ACTION_VIEW.equals(intent.getAction()) || intent.getDataString() == null) {
			return "";
		}
		String link = intent.getDataString();
		activity.setIntent(new Intent(Intent.ACTION_MAIN));
		return link.length() > 60000 ? "" : link;
	}

	/** False when it can't be done. Godot brings the class that lets other apps read one of our files. */
	public static boolean sharePicture(Activity activity, String path, String words) {
		try {
			Uri at = (Uri) Class.forName("androidx.core.content.FileProvider").getMethod("getUriForFile", Context.class, String.class, File.class)
					.invoke(null, activity, activity.getPackageName() + ".fileprovider", new File(path));
			Intent send = new Intent(Intent.ACTION_SEND);
			send.setType("image/png");
			send.putExtra(Intent.EXTRA_STREAM, at);
			send.putExtra(Intent.EXTRA_TEXT, words);
			send.setClipData(android.content.ClipData.newRawUri(null, at));
			send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
			activity.startActivity(Intent.createChooser(send, null));
			return true;
		} catch (Exception e) {
			android.util.Log.w("GeoKart", "sharing a picture", e);
			return false;
		}
	}

	public static void share(Activity activity, String words) {
		Intent send = new Intent(Intent.ACTION_SEND);
		send.setType("text/plain");
		send.putExtra(Intent.EXTRA_TEXT, words);
		activity.startActivity(Intent.createChooser(send, null));
	}
}
