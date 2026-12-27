package io.github.amruthwo.geokart;

import android.app.Activity;
import android.app.Presentation;
import android.content.Context;
import android.graphics.Point;
import android.hardware.display.DisplayManager;
import android.opengl.EGL14;
import android.opengl.EGLConfig;
import android.opengl.EGLContext;
import android.opengl.EGLDisplay;
import android.opengl.EGLSurface;
import android.opengl.GLES30;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Looper;
import android.util.Log;
import android.view.Display;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;

/**
 * The lower screen of a handheld with two. The game draws a page into a texture, and show() copies it there.
 * show() has to be called where the game draws, because it shares the game's graphics context.
 */
public final class SecondScreen {
	private static final Object LOCK = new Object();
	private static Presentation window;              // these four belong to Android's main thread, or hold LOCK
	private static SurfaceHolder holder;
	private static int turn;                         // counts surfaces, so the drawing side sees a new one
	private static final StringBuilder touches = new StringBuilder();
	private static Handler painter;                  // runs the copying
	private static volatile boolean busy;            // still copying the last picture, so skip this one
	private static EGLSurface target = EGL14.EGL_NO_SURFACE;   // the rest belongs to that thread
	private static EGLContext context;
	private static EGLContext made;                  // the game's context that ours shares with; a new object each time, so compare with equals
	private static int drawnTurn = -1;
	private static int frame;
	private static boolean told;

	private SecondScreen() {}

	private static Display find(Context context) {
		DisplayManager all = (DisplayManager) context.getSystemService(Context.DISPLAY_SERVICE);
		for (Display d : all.getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION))
			if (d.getDisplayId() != Display.DEFAULT_DISPLAY && d.isValid()) return d;
		return null;
	}

	/** "width height" of the other screen, or "" without one. */
	public static String size(Context context) {
		Display d = find(context);
		if (d == null) return "";
		Point p = new Point();
		d.getRealSize(p);
		return p.x + " " + p.y;
	}

	public static void open(final Activity activity) {
		new Handler(Looper.getMainLooper()).post(new Runnable() {
			@Override public void run() {
				if (window != null || activity.isFinishing()) return;
				Display d = find(activity);
				if (d == null) return;
				Presentation p = new Presentation(activity, d);
				SurfaceView view = new SurfaceView(p.getContext());
				view.getHolder().addCallback(new SurfaceHolder.Callback() {
					@Override public void surfaceCreated(SurfaceHolder h) {}
					@Override public void surfaceChanged(SurfaceHolder h, int format, int w, int tall) {
						synchronized (LOCK) { holder = h; turn++; }
					}
					@Override public void surfaceDestroyed(SurfaceHolder h) {
						synchronized (LOCK) { if (holder == h) holder = null; }
					}
				});
				view.setOnTouchListener(new View.OnTouchListener() {
					@Override public boolean onTouch(View v, MotionEvent e) { note(v, e); return true; }
				});
				p.setContentView(view);
				p.setCancelable(false);
				// Never takes the keyboard's place, so the buttons keep going to the game.
				p.getWindow().addFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS);
				p.getWindow().setLayout(WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT);
				view.setSystemUiVisibility(View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
				try {
					p.show();
					window = p;
				} catch (WindowManager.InvalidDisplayException gone) {
					window = null;
				}
			}
		});
	}

	public static void close() {
		new Handler(Looper.getMainLooper()).post(new Runnable() {
			@Override public void run() {
				if (window != null) window.dismiss();
				window = null;
			}
		});
	}

	/** Remembers touches for the game: finger, what it did (0 down, 1 up, 2 moved), and where, from 0 to 1. */
	private static void note(View v, MotionEvent e) {
		synchronized (touches) {
			if (touches.length() > 20000) touches.setLength(0);
			int what = e.getActionMasked();
			for (int i = 0; i < e.getPointerCount(); i++) {
				int did = 2;
				if (what == MotionEvent.ACTION_CANCEL || what == MotionEvent.ACTION_UP) did = 1;
				else if (what == MotionEvent.ACTION_DOWN) did = 0;
				else if (what != MotionEvent.ACTION_MOVE) {
					if (i != e.getActionIndex()) continue;
					did = what == MotionEvent.ACTION_POINTER_DOWN ? 0 : 1;
				}
				touches.append(e.getPointerId(i)).append(' ').append(did).append(' ').append(e.getX(i) / Math.max(v.getWidth(), 1)).append(' ').append(e.getY(i) / Math.max(v.getHeight(), 1)).append('\n');
			}
		}
	}

	public static String takeTouches() {
		synchronized (touches) {
			if (touches.length() == 0) return "";
			String all = touches.toString();
			touches.setLength(0);
			return all;
		}
	}

	/**
	 * Copies a texture to the other screen. The copying happens on a thread of its own, because that screen
	 * sometimes keeps whoever draws to it waiting, and the race shouldn't.
	 */
	public static void show(final int texture, final int width, final int height) {
		if (busy || texture == 0) return;
		final EGLDisplay display = EGL14.eglGetCurrentDisplay();
		final EGLContext game = EGL14.eglGetCurrentContext();
		if (game == EGL14.EGL_NO_CONTEXT) return;
		synchronized (LOCK) { if (holder == null) return; }
		if (painter == null) {
			HandlerThread thread = new HandlerThread("SecondScreen");
			thread.start();
			painter = new Handler(thread.getLooper());
		}
		// The copy waits on the graphics chip until the page is finished.
		final long done = GLES30.glFenceSync(GLES30.GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
		GLES30.glFlush();
		busy = true;
		painter.post(new Runnable() {
			@Override public void run() {
				try {
					synchronized (LOCK) { copy(display, game, done, texture, width, height); }
				} finally {
					busy = false;
				}
			}
		});
	}

	private static void copy(EGLDisplay display, EGLContext game, long done, int texture, int width, int height) {
		if (target != EGL14.EGL_NO_SURFACE && (holder == null || drawnTurn != turn || !game.equals(made))) {
			EGL14.eglMakeCurrent(display, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT);
			EGL14.eglDestroySurface(display, target);
			EGL14.eglDestroyContext(display, context);
			target = EGL14.EGL_NO_SURFACE;
		}
		if (holder == null || !holder.getSurface().isValid()) return;
		if (target == EGL14.EGL_NO_SURFACE && !begin(display, game)) return;
		GLES30.glWaitSync(done, 0, GLES30.GL_TIMEOUT_IGNORED);
		GLES30.glDeleteSync(done);
		GLES30.glBindFramebuffer(GLES30.GL_READ_FRAMEBUFFER, frame);
		GLES30.glFramebufferTexture2D(GLES30.GL_READ_FRAMEBUFFER, GLES30.GL_COLOR_ATTACHMENT0, GLES30.GL_TEXTURE_2D, texture, 0);
		int[] wide = new int[1];
		int[] tall = new int[1];
		EGL14.eglQuerySurface(display, target, EGL14.EGL_WIDTH, wide, 0);
		EGL14.eglQuerySurface(display, target, EGL14.EGL_HEIGHT, tall, 0);
		GLES30.glBlitFramebuffer(0, 0, width, height, 0, tall[0], wide[0], 0, GLES30.GL_COLOR_BUFFER_BIT, GLES30.GL_LINEAR);
		int wrong = GLES30.glGetError();
		if (wrong != 0 && !told) {
			told = true;
			Log.w("GeoKart", "The lower screen can't be drawn: " + wrong + ", state " + GLES30.glCheckFramebufferStatus(GLES30.GL_READ_FRAMEBUFFER) + ", texture " + texture);
		}
		EGL14.eglSwapBuffers(display, target);
	}

	/** Opens a graphics context that shares the game's textures, on this thread. */
	private static boolean begin(EGLDisplay display, EGLContext game) {
		int[] id = new int[1];
		EGL14.eglQueryContext(display, game, EGL14.EGL_CONFIG_ID, id, 0);
		EGLConfig[] config = new EGLConfig[1];
		int[] found = new int[1];
		EGL14.eglChooseConfig(display, new int[] {EGL14.EGL_CONFIG_ID, id[0], EGL14.EGL_NONE}, 0, config, 0, 1, found, 0);
		if (found[0] == 0) return false;
		EGLContext own = EGL14.eglCreateContext(display, config[0], game, new int[] {EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE}, 0);
		if (own == null || own == EGL14.EGL_NO_CONTEXT) return false;
		EGLSurface surface = EGL14.eglCreateWindowSurface(display, config[0], holder.getSurface(), new int[] {EGL14.EGL_NONE}, 0);
		if (surface == null || surface == EGL14.EGL_NO_SURFACE || !EGL14.eglMakeCurrent(display, surface, surface, own)) {
			if (surface != null && surface != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(display, surface);
			EGL14.eglDestroyContext(display, own);
			return false;
		}
		target = surface;
		context = own;
		made = game;
		drawnTurn = turn;
		int[] one = new int[1];
		GLES30.glGenFramebuffers(1, one, 0);
		frame = one[0];
		return true;
	}
}
