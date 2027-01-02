package io.github.amruthwo.geokart;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.net.Uri;
import java.io.File;

/** Hands a downloaded update to Android, which asks the player and only accepts one signed with the same key. */
public final class Updater {
	private Updater() {}

	/** False when it isn't a newer version of this very app, or can't be opened. */
	public static boolean install(Activity activity, String path) {
		try {
			PackageInfo told = activity.getPackageManager().getPackageArchiveInfo(path, 0);
			PackageInfo mine = activity.getPackageManager().getPackageInfo(activity.getPackageName(), 0);
			if (told == null || !mine.packageName.equals(told.packageName) || told.versionCode <= mine.versionCode) return false;
			Uri at = (Uri) Class.forName("androidx.core.content.FileProvider").getMethod("getUriForFile", Context.class, String.class, File.class)
					.invoke(null, activity, activity.getPackageName() + ".fileprovider", new File(path));
			Intent open = new Intent(Intent.ACTION_VIEW);
			open.setDataAndType(at, "application/vnd.android.package-archive");
			open.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
			activity.startActivity(open);
			return true;
		} catch (Exception e) {
			android.util.Log.w("GeoKart", "installing an update", e);
			return false;
		}
	}
}
