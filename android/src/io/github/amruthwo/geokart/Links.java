package io.github.amruthwo.geokart;

import android.app.Activity;
import android.content.Intent;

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

	public static void share(Activity activity, String words) {
		Intent send = new Intent(Intent.ACTION_SEND);
		send.setType("text/plain");
		send.putExtra(Intent.EXTRA_TEXT, words);
		activity.startActivity(Intent.createChooser(send, null));
	}
}
