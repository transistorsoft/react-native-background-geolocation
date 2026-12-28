package com.transistorsoft.rnbackgroundgeolocation;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import android.app.Activity;
import android.content.Context;

import com.facebook.react.bridge.BridgeReactContext;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.bridge.PromiseImpl;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.bridge.WritableMap;
import com.transistorsoft.locationmanager.event.EventManager;
import com.transistorsoft.locationmanager.lifecycle.LifecycleManager;

import org.junit.After;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.Robolectric;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.android.controller.ActivityController;
import org.robolectric.annotation.Config;
import org.robolectric.annotation.Implementation;
import org.robolectric.annotation.Implements;
import org.robolectric.shadows.ShadowLooper;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * (WO-244) React Native keeps this module when the Activity is destroyed and the process lives on.  A headless task's
 * ready() then left it marked ready, so the reopened app's own ready() was answered without reaching the SDK, which held
 * the app's events for good.
 *
 * The real module against the real SDK: only the two methods that build a native map, which needs React Native's C++, are
 * shadowed.
 */
@RunWith(RobolectricTestRunner.class)
@Config(sdk = 34, shadows = ReadyAfterHeadlessWo244Test.ShadowModule.class,
        instrumentedPackages = "com.transistorsoft.rnbackgroundgeolocation")
public class ReadyAfterHeadlessWo244Test {

    @Implements(RNBackgroundGeolocationModule.class)
    public static class ShadowModule {
        @Implementation protected ReadableMap setHeadlessJobService(ReadableMap config) { return config; }
        @Implementation protected WritableMap getState() { return new JavaOnlyMap(); }
    }

    private static final String EVENT = "wo-244";

    private Context context;
    private BridgeReactContext react;
    private RNBackgroundGeolocationModule module;
    private ActivityController<Activity> activity;
    private Thread.UncaughtExceptionHandler originalHandler;
    private final List<Object> received = new ArrayList<>();
    private int resolved = 0;

    @Before
    public void setUp() {
        originalHandler = Thread.getDefaultUncaughtExceptionHandler();
        context = RuntimeEnvironment.getApplication();
        react = new BridgeReactContext(context);
        module = new RNBackgroundGeolocationModule(react);
    }

    @After
    public void tearDown() {
        Thread.setDefaultUncaughtExceptionHandler(originalHandler);
    }

    /** One test for both: the SDK's singletons outlive a test, tied to its Application, and only the SDK can reset them. */
    @Test
    public void test_wo_244_reopenedAfterAHeadlessReady_receivesEvents() {
        open();
        ready(true);
        reopenAfterAHeadlessReady(true);    // redirected to setConfig
        reopenAfterAHeadlessReady(false);   // ignored
    }

    private void reopenAfterAHeadlessReady(boolean reset) {
        final String half = "reset: " + reset + ": ";
        received.clear();
        // The Activity is destroyed; the module and its JavaScript live on.
        activity.pause().stop().destroy();
        react.onHostDestroy();
        idle();
        assertTrue(half + "precondition: headless", LifecycleManager.getInstance(context).isHeadlessConfirmed());

        ready(reset);   // the headless task's

        open();
        assertFalse(half + "precondition: reopened", LifecycleManager.getInstance(context).isHeadlessConfirmed());
        final EventManager events = EventManager.getInstance(context);
        events.removeListeners(EVENT);
        events.addListener(EVENT, (EventManager.EventListener<Object>) received::add);
        events.emit(EVENT, "before");
        idle();
        assertEquals(half + "precondition: held until the app calls ready()", Collections.emptyList(), received);

        resolved = 0;
        ready(reset);   // the app's own
        events.emit(EVENT, "after");
        idle();

        assertEquals(half + "the app's events", Arrays.<Object>asList("before", "after"), received);
        assertEquals(half + "ready() resolves, once", 1, resolved);
    }

    private void open() {
        activity = Robolectric.buildActivity(Activity.class).create().start().resume();
        // ProcessLifecycleOwner does not run here, and up to 4.8.1 only its ON_START takes the SDK out of headless.
        LifecycleManager.getInstance(context).setHeadless(false);
        react.onHostResume(activity.get());
        idle();
    }

    private void ready(boolean reset) {
        final JavaOnlyMap app = new JavaOnlyMap();
        app.putBoolean("stopOnTerminate", false);
        app.putBoolean("enableHeadless", true);
        final JavaOnlyMap params = new JavaOnlyMap();
        params.putBoolean("reset", reset);
        params.putMap("app", app);
        module.ready(params, new PromiseImpl(args -> resolved++, args -> {
            throw new AssertionError("ready() rejected");
        }));
        idle();
    }

    private static void idle() {
        ShadowLooper.idleMainLooper();
    }
}
