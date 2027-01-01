package com.transistorsoft.rnbackgroundgeolocation;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;

import android.app.Activity;
import android.content.Context;

import com.facebook.react.bridge.BridgeReactContext;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.bridge.PromiseImpl;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.bridge.WritableMap;
import com.transistorsoft.locationmanager.event.EventManager;
import com.transistorsoft.locationmanager.event.EventName;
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
import org.robolectric.annotation.RealObject;
import org.robolectric.shadows.ShadowLooper;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * (#2681) The SDK's EventManager outlives React.  A React reload builds a new module while the old one's subscriptions
 * are still registered, so each event reached JavaScript once per instance and every old instance stayed in memory.
 *
 * The real module against the real SDK: only the methods that need React Native's C++ are shadowed.
 */
@RunWith(RobolectricTestRunner.class)
@Config(sdk = 34, shadows = InvalidateClosesSubscriptionsTest.ShadowModule.class,
        instrumentedPackages = "com.transistorsoft.rnbackgroundgeolocation")
public class InvalidateClosesSubscriptionsTest {

    /** Which instance emitted, in order. */
    private static final List<RNBackgroundGeolocationModule> emitters = new ArrayList<>();
    /** Which instance was told of a play-services error, in order. */
    private static final List<RNBackgroundGeolocationModule> playServices = new ArrayList<>();

    @Implements(RNBackgroundGeolocationModule.class)
    public static class ShadowModule {
        @RealObject RNBackgroundGeolocationModule real;
        @Implementation protected ReadableMap setHeadlessJobService(ReadableMap config) { return config; }
        @Implementation protected WritableMap getState() { return new JavaOnlyMap(); }
        @Implementation protected void sendEvent(String name, Boolean value) { emitters.add(real); }
        @Implementation protected void handlePlayServicesConnectError(Integer code) { playServices.add(real); }
    }

    private Context context;
    private ActivityController<Activity> activity;
    private Thread.UncaughtExceptionHandler originalHandler;

    @Before
    public void setUp() {
        originalHandler = Thread.getDefaultUncaughtExceptionHandler();
        context = RuntimeEnvironment.getApplication();
        emitters.clear();
        playServices.clear();
    }

    @After
    public void tearDown() {
        Thread.setDefaultUncaughtExceptionHandler(originalHandler);
    }

    /** One test for all: the SDK's singletons outlive a test, tied to its Application, and only the SDK can reset them. */
    @Test
    public void test_2681_invalidateClosesOnlyItsOwnSubscriptions() {
        activity = Robolectric.buildActivity(Activity.class).create().start().resume();
        LifecycleManager.getInstance(context).setHeadless(false);
        idle();
        assertFalse("precondition: foreground", LifecycleManager.getInstance(context).isHeadlessConfirmed());

        // 1. A first instance receives each event once.
        final RNBackgroundGeolocationModule first = open();
        emit();
        assertEquals("one instance", Collections.singletonList(first), emitters);

        // 2. New Architecture order: the old instance is invalidated, then the new one starts.
        first.invalidate();
        emitters.clear();
        emit();
        assertEquals("nobody listens between the two", Collections.emptyList(), emitters);
        final RNBackgroundGeolocationModule second = open();
        emit();
        playServicesError();
        assertEquals("after a reload, only the new instance", Collections.singletonList(second), emitters);
        assertEquals("the play-services error, once", Collections.singletonList(second), playServices);

        // 3. Old-architecture order: the new instance has registered before the old one is invalidated, on another thread.
        final RNBackgroundGeolocationModule third = open();
        second.invalidate();
        emitters.clear();
        playServices.clear();
        emit();
        playServicesError();
        assertEquals("a late invalidate() keeps the new instance's", Collections.singletonList(third), emitters);
        assertEquals("and its play-services listener", Collections.singletonList(third), playServices);

        // 4. Twice, and before ready(), are harmless.
        third.invalidate();
        third.invalidate();
        new RNBackgroundGeolocationModule(new BridgeReactContext(context)).invalidate();
        emitters.clear();
        emit();
        assertEquals("all closed", Collections.emptyList(), emitters);
    }

    private RNBackgroundGeolocationModule open() {
        final BridgeReactContext react = new BridgeReactContext(context);
        final RNBackgroundGeolocationModule module = new RNBackgroundGeolocationModule(react);
        react.onHostResume(activity.get());
        idle();
        final JavaOnlyMap app = new JavaOnlyMap();
        app.putBoolean("stopOnTerminate", false);
        final JavaOnlyMap params = new JavaOnlyMap();
        params.putBoolean("reset", true);
        params.putMap("app", app);
        module.ready(params, new PromiseImpl(args -> { }, args -> {
            throw new AssertionError("ready() rejected: " + Arrays.toString(args));
        }));
        idle();
        emitters.clear();       // ready() itself may fire enabledchange
        return module;
    }

    private void emit() {
        EventManager.getInstance(context).emit(EventName.ENABLEDCHANGE, Boolean.TRUE);
        idle();
    }

    private void playServicesError() {
        EventManager.getInstance(context).emit(EventName.GOOGLE_PLAY_SERVICES_CONNECT_ERROR, 2);
        idle();
    }

    private static void idle() {
        ShadowLooper.idleMainLooper();
    }
}
