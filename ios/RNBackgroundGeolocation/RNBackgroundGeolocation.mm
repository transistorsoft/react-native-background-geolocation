//
//  RNBackgroundGeolocation.m
//  RNBackgroundGeolocation
//
//  Created by Christopher Scott on 2015-04-19.
//  Copyright (c) 2015 Transistor Software. All rights reserved.
//
#import "RNBackgroundGeolocation.h"

#ifdef RCT_NEW_ARCH_ENABLED
#import <ReactCodegen/RNBackgroundGeolocation/RNBackgroundGeolocation.h>

#import <React/RCTBridge+Private.h>

using namespace facebook;
using namespace facebook::react;
#endif


#import <Foundation/Foundation.h>
#import <CoreLocation/CoreLocation.h>
#import <UIKit/UIKit.h>
#import <React/RCTUtils.h>
#import <TSLocationManager/TSLocationManager.h>

static NSString *const TS_LOCATION_MANAGER_TAG = @"TSLocationManager";

static NSString *const EVENT_LOCATION           = @"location";
static NSString *const EVENT_WATCHPOSITION      = @"watchposition";
static NSString *const EVENT_PROVIDERCHANGE     = @"providerchange";
static NSString *const EVENT_MOTIONCHANGE       = @"motionchange";
static NSString *const EVENT_ACTIVITYCHANGE     = @"activitychange";
static NSString *const EVENT_LOCATIONFILTER     = @"locationfilter";
static NSString *const EVENT_GEOFENCESCHANGE    = @"geofenceschange";
static NSString *const EVENT_HTTP               = @"http";
static NSString *const EVENT_SCHEDULE           = @"schedule";
static NSString *const EVENT_GEOFENCE           = @"geofence";
static NSString *const EVENT_HEARTBEAT          = @"heartbeat";
static NSString *const EVENT_POWERSAVECHANGE    = @"powersavechange";
static NSString *const EVENT_CONNECTIVITYCHANGE = @"connectivitychange";
static NSString *const EVENT_ENABLEDCHANGE      = @"enabledchange";
static NSString *const EVENT_NOTIFICATIONACTION = @"notificationaction";
static NSString *const EVENT_AUTHORIZATION      = @"authorization";

@implementation RNBackgroundGeolocation {
    BOOL ready;
    // (WO-245) What this instance opened in the SDK, which outlives it: event name -> listener token, and watch ids.
    NSMutableDictionary<NSString*, NSString*> *listenerTokens;
    NSMutableSet<NSNumber*> *watchIds;
}

@synthesize locationManager;

RCT_EXPORT_MODULE();

+(BOOL)requiresMainQueueSetup
{
    return YES;
}

/**
 * Create TSLocationManager instance
 */
-(instancetype)init
{
    self = [super init];
    if (self) {
        ready = NO;
        listenerTokens = [NSMutableDictionary new];
        watchIds = [NSMutableSet new];

        // Build event-listener blocks
        // TSLocationManager instance
        locationManager = [TSLocationManager sharedInstance];

        // Provide a view controller for the SDK's alerts.  (#2675) UIApplicationDelegate.window is optional: a UIScene
        // app's AppDelegate (React Native 0.88's template) has none, and sending it -window throws.  Fall back to the
        // scene's key window.
        id<UIApplicationDelegate> appDelegate = [[UIApplication sharedApplication] delegate];
        UIWindow *window = [appDelegate respondsToSelector:@selector(window)] ? appDelegate.window : nil;
        locationManager.viewController = (window ?: RCTKeyWindow()).rootViewController;
    }
    return self;
}

-(void) registerEventListeners {
    __typeof(self) __weak me = self;
    
    listenerTokens[TSEventNameLocation] = [locationManager onLocation:^(TSLocationEvent *event) {
        [me sendEvent:EVENT_LOCATION body:[event toDictionary]];
    } failure:^(NSError *error) {
        [me sendEvent:EVENT_LOCATION body: @{@"error":@(error.code)}];
    }];
    listenerTokens[TSEventNameMotionChange] = [locationManager onMotionChange:^(TSLocationEvent *event) {
        [me sendEvent:EVENT_MOTIONCHANGE body:@{@"isMoving":@(event.isMoving), @"location":[event toDictionary]}];
    }];
    listenerTokens[TSEventNameActivityChange] = [locationManager onActivityChange:^(TSActivityChangeEvent *event) {
        NSDictionary *params = @{@"activity": event.activity, @"confidence": @(event.confidence)};
        [me sendEvent:EVENT_ACTIVITYCHANGE body:params];
    }];
    listenerTokens[TSEventNameLocationFilter] = [locationManager onLocationFilter:^(TSLocationFilterEvent *event) {
        [me sendEvent:EVENT_LOCATIONFILTER body:[event toDictionary]];
    }];
    listenerTokens[TSEventNameHeartbeat] = [locationManager onHeartbeat:^(TSHeartbeatEvent *event) {
        [me sendEvent:EVENT_HEARTBEAT body:[event toDictionary]];
    }];
    listenerTokens[TSEventNameGeofence] = [locationManager onGeofence:^(TSGeofenceEvent *event) {
        NSMutableDictionary *params = [[event toDictionary] mutableCopy];
        //[params setObject:[event.location toDictionary] forKey:@"location"];
        [me sendEvent:EVENT_GEOFENCE body:params];
    }];
    listenerTokens[TSEventNameGeofencesChange] = [locationManager onGeofencesChange:^(TSGeofencesChangeEvent *event) {
        [me sendEvent:EVENT_GEOFENCESCHANGE body:[event toDictionary]];
    }];
    listenerTokens[TSEventNameHttp] = [locationManager onHttp:^(TSHttpEvent *response) {
        NSDictionary *params = @{@"success": @(response.isSuccess), @"status": @(response.statusCode), @"responseText":response.responseText};
        [me sendEvent:EVENT_HTTP body:params];
    }];
    listenerTokens[TSEventNameProviderChange] = [locationManager onProviderChange:^(TSProviderChangeEvent *event) {
        [me sendEvent:EVENT_PROVIDERCHANGE body:[event toDictionary]];
    }];
    listenerTokens[TSEventNameSchedule] = [locationManager onSchedule:^(TSScheduleEvent *event) {
        [me sendEvent:EVENT_SCHEDULE body:event.state];
    }];
    listenerTokens[TSEventNamePowerSaveChange] = [locationManager onPowerSaveChange:^(TSPowerSaveChangeEvent *event) {
        [me sendEvent:EVENT_POWERSAVECHANGE body:@(event.isPowerSaveMode)];
    }];
    listenerTokens[TSEventNameConnectivityChange] = [locationManager onConnectivityChange:^(TSConnectivityChangeEvent *event) {
        NSDictionary *params = @{@"connected":@(event.hasConnection)};
        [me sendEvent:EVENT_CONNECTIVITYCHANGE body:params];
    }];
    listenerTokens[TSEventNameEnabledChange] = [locationManager onEnabledChange:^(TSEnabledChangeEvent *event) {
        [me sendEvent:EVENT_ENABLEDCHANGE body:@(event.enabled)];
    }];
    listenerTokens[TSEventNameAuthorization] = [locationManager onAuthorization:^(TSAuthorizationEvent *event) {
        [me sendEvent:EVENT_AUTHORIZATION body:[event toDictionary]];
    }];
}

- (NSArray<NSString *> *)supportedEvents {
    return @[
        EVENT_LOCATION,
        EVENT_PROVIDERCHANGE,
        EVENT_MOTIONCHANGE,
        EVENT_ACTIVITYCHANGE,
        EVENT_LOCATIONFILTER,
        EVENT_GEOFENCESCHANGE,
        EVENT_POWERSAVECHANGE,
        EVENT_HTTP,
        EVENT_SCHEDULE,
        EVENT_GEOFENCE,
        EVENT_HEARTBEAT,
        EVENT_WATCHPOSITION,
        EVENT_CONNECTIVITYCHANGE,
        EVENT_ENABLEDCHANGE,
        EVENT_NOTIFICATIONACTION,
        EVENT_AUTHORIZATION
    ];
}

RCT_EXPORT_METHOD(registerPlugin:(NSString*)pluginName)
{
    TSConfig *config = [TSConfig sharedInstance];
    [config registerPlugin:pluginName];
}

RCT_EXPORT_METHOD(reset:(NSDictionary*)params
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject)
{
    TSConfig *config = [TSConfig sharedInstance];
    @try {
        if ([[params allKeys] count] > 0) {
            [config resetWithDictionary:params];   // (WO-039) one commit, as in ready()
        } else {
            [config reset];
        }
        resolve([config toDictionary]);
    }
    @catch (NSException *exception) {
        // Mirror old behaviour: there was no explicit failure path before, so reject with a generic error.
        reject(@"reset_error", exception.reason, nil);
    }
}

/**
 * configure plugin
 */
RCT_EXPORT_METHOD(ready:(NSDictionary*)params
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject)
{
    BOOL resetFlag = (params[@"reset"]) ? [params[@"reset"] boolValue] : YES;

    // If already ready, behave like before but resolve the promise.
    if (ready) {
        TSConfig *config = [TSConfig sharedInstance];
        if (resetFlag) {
            [locationManager log:@"warn" message:@"#ready already called.  Redirecting to #setConfig"];
            [config updateWithDictionary:params];
        } else {
            [locationManager log:@"warn" message:@"#ready already called.  Ignored Config since reset: false"];
        }
        resolve([config toDictionary]);
        return;
    }

    ready = YES;
    [self registerEventListeners];

    dispatch_async(dispatch_get_main_queue(), ^{
        TSConfig *config = [TSConfig sharedInstance];
        @try {
            if (config.isFirstBoot) {
                [config updateWithDictionary:params];
            } else {
                if (resetFlag) {
                    // (WO-039) ONE commit: -resetConfig:YES then -updateWithDictionary: diffed against the
                    // defaults — unchanged keys re-fired every launch, omitted keys reverted with no event.
                    [config resetWithDictionary:params];
                } else if ([params objectForKey:@"authorization"]) {
                    [config batchUpdate:^(TSConfig * _Nonnull cfg) {
                        [cfg.authorization updateWithDictionary:[params objectForKey:@"authorization"]];
                    }];
                }
            }
            [self.locationManager ready];
            resolve([config toDictionary]);
        }
        @catch (NSException *exception) {
            reject(@"ready_error", exception.reason, nil);
        }
    });
}



RCT_EXPORT_METHOD(removeAllListeners:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager removeListeners];
    resolve(@(YES));
}


RCT_EXPORT_METHOD(setConfig:(NSDictionary*)params resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    TSConfig *config = [TSConfig sharedInstance];
    [config updateWithDictionary:params];
    resolve([config toDictionary]);
}

-(NSDictionary*)getState
{
    return [locationManager getState];
}

RCT_EXPORT_METHOD(getState:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    NSDictionary *state = [locationManager getState];
    resolve(state);
}

/**
 * Turn on background geolocation
 */
RCT_EXPORT_METHOD(start:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.locationManager start];
        resolve([self.locationManager getState]);
    });
}
/**
 * Turn it off
 */
RCT_EXPORT_METHOD(stop:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager stop];
    resolve([locationManager getState]);
}

/**
 * Start schedule
 */
RCT_EXPORT_METHOD(startSchedule:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.locationManager startSchedule];
        resolve([self.locationManager getState]);
    });
}

/**
 * Stop schedule
 */
RCT_EXPORT_METHOD(stopSchedule:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.locationManager stopSchedule];
        resolve([self.locationManager getState]);
    });
}

/**
 * Start schedule
 */
RCT_EXPORT_METHOD(startGeofences:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        TSConfig *config = [TSConfig sharedInstance];
        [self.locationManager startGeofences];
        resolve([config toDictionary]);
    });
}

/**
 * Change pace to moving/stopped
 * @param {Boolean} isMoving
 */
RCT_EXPORT_METHOD(changePace:(BOOL)moving resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager changePace:moving];
    // (WO-033) The State the types declare, read after the void core call — the shape start()
    // uses at :262.  This resolved @(YES) until now: `true` even for changePace(false).  No
    // main-queue hop is added: -changePace: is not -start:, and the read is the statement after.
    resolve([locationManager getState]);
}

RCT_EXPORT_METHOD(beginBackgroundTask:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    resolve(@([locationManager createBackgroundTask]));
}
/**
 * Called by js to signify the end of a background-geolocation event
 */
RCT_EXPORT_METHOD(finish:(NSInteger)taskId resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager stopBackgroundTask:taskId];
    resolve(@(taskId));
}

RCT_EXPORT_METHOD(finishHeadlessTask:(double)taskId
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject)
{
    // iOS doesn't use RN Headless JS.
    resolve(@(YES));
}

RCT_EXPORT_METHOD(getCurrentPosition:(NSDictionary*)options resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    TSCurrentPositionRequest *request = [TSCurrentPositionRequest requestWithSuccess:^(TSLocationEvent *event) {
        resolve([event toDictionary]);
    } failure:^(NSError *error) {
        reject(@"get_current_position_error", error.localizedDescription, error);
    }];

    if (options[@"timeout"]) {
        request.timeout = [options[@"timeout"] doubleValue];
    }
    if (options[@"maximumAge"]) {
        request.maximumAge = [options[@"maximumAge"] doubleValue];
    }
    if (options[@"allowStale"]) {
        request.allowStale = [options[@"allowStale"] boolValue];
    }
    if (options[@"persist"]) {
        request.persist = [options[@"persist"] boolValue];
    }
    if (options[@"samples"]) {
        request.samples = [options[@"samples"] intValue];
    }
    if (options[@"desiredAccuracy"]) {
        request.desiredAccuracy = [options[@"desiredAccuracy"] doubleValue];
    }
    if (options[@"extras"]) {
        request.extras = options[@"extras"];
    }
    [locationManager getCurrentPosition:request];
}

RCT_EXPORT_METHOD(watchPosition:(NSDictionary*)options resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    // (WO-245) Weak: the SDK keeps this block for as long as the watch runs, which kept the whole module alive.
    __typeof(self) __weak me = self;
    TSWatchPositionRequest *request = [TSWatchPositionRequest requestWithSuccess:^(TSLocationStreamEvent *event) {
        [me sendEvent:EVENT_WATCHPOSITION body:[event.locationEvent toDictionary]];
    } failure:^(NSError *error) {
        // No reject; stream API
    }];

    if (options[@"interval"])           { request.interval = [options[@"interval"] doubleValue]; }
    if (options[@"desiredAccuracy"])    { request.desiredAccuracy = [options[@"desiredAccuracy"] doubleValue]; }
    if (options[@"persist"])            { request.persist = [options[@"persist"] boolValue]; }
    if (options[@"extras"])             { request.extras = options[@"extras"]; }
    if (options[@"timeout"])            { request.timeout = [options[@"timeout"] doubleValue]; }

    NSInteger watchId = [locationManager watchPosition:request];
    [watchIds addObject:@(watchId)];
    resolve(@(watchId));
}

RCT_EXPORT_METHOD(stopWatchPosition:(NSInteger)watchId resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager stopWatchPosition:watchId];
    [watchIds removeObject:@(watchId)];
    resolve(@(YES));
}

RCT_EXPORT_METHOD(getLocations:(NSDictionary*)params resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    LocationQuery *query = [[LocationQuery alloc] initWithDictionary:params];
    [locationManager getLocations:query success:^(NSArray* records) {
        resolve(records);
    } failure:^(NSString* error) {
        reject(@"get_locations_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(sync:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager sync:^(NSArray* records) {
        resolve(records);
    } failure:^(NSError* error) {
        reject(@"sync_error", error.localizedDescription, error);
    }];
}

RCT_EXPORT_METHOD(getGeofences:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager getGeofences:^(NSArray* geofences) {
        NSMutableArray *result = [NSMutableArray new];
        for (TSGeofence *geofence in geofences) { [result addObject:[geofence toDictionary]]; }
        resolve(result);
    } failure:^(NSString* error) {
        reject(@"get_geofences_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(getGeofence:(NSString*)identifier resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager getGeofence:identifier success:^(TSGeofence* geofence) {
        resolve([geofence toDictionary]);
    } failure:^(NSString* error) {
        reject(@"get_geofence_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(geofenceExists:(NSString*)identifier resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager geofenceExists:identifier callback:^(BOOL exists) {
        resolve(@(exists));
    }];
}

RCT_EXPORT_METHOD(addGeofence:(NSDictionary*)params resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    TSGeofence *geofence = [self buildGeofence:params];
    if (!geofence) {
        NSString *error = [NSString stringWithFormat:@"Invalid geofence data: %@", params];
        reject(@"add_geofence_error", error, nil);
        return;
    }
    [locationManager addGeofence:geofence success:^{
        resolve(@(YES));
    } failure:^(NSString *error) {
        reject(@"add_geofence_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(addGeofences:(NSArray*) data resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    NSMutableArray *geofences = [NSMutableArray new];
    for (NSDictionary *params in data) {
        TSGeofence *geofence = [self buildGeofence:params];
        if (geofence != nil) {
            [geofences addObject:geofence];
        } else {
            NSString *error = [NSString stringWithFormat:@"Invalid geofence data: %@", params];
            reject(@"add_geofences_error", error, nil);
            return;
        }
    }
    [locationManager addGeofences:geofences success:^{
        resolve(@(YES));
    } failure:^(NSString *error) {
        reject(@"add_geofences_error", error, nil);
    }];
}

-(TSGeofence*) buildGeofence:(NSDictionary*)params {

    if (!params[@"identifier"] || (!params[@"vertices"] && (!params[@"radius"] || !params[@"latitude"] || !params[@"longitude"]))) {
        return nil;
    }

    return [[TSGeofence alloc] initWithIdentifier: params[@"identifier"]
                                           radius: [params[@"radius"] doubleValue]
                                         latitude: [params[@"latitude"] doubleValue]
                                        longitude: [params[@"longitude"] doubleValue]
                                    notifyOnEntry: (params[@"notifyOnEntry"]) ? [params[@"notifyOnEntry"] boolValue]  : NO
                                     notifyOnExit: (params[@"notifyOnExit"])  ? [params[@"notifyOnExit"] boolValue] : NO
                                    notifyOnDwell: (params[@"notifyOnDwell"]) ? [params[@"notifyOnDwell"] boolValue] : NO
                                   loiteringDelay: (params[@"loiteringDelay"]) ? [params[@"loiteringDelay"] doubleValue] : 0
                                           extras: params[@"extras"]
                                         vertices: params[@"vertices"]];
}

RCT_EXPORT_METHOD(removeGeofence:(NSString*)identifier resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager removeGeofence:identifier success:^{
        resolve(@(YES));
    } failure:^(NSString* error) {
        reject(@"remove_geofence_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(removeGeofences:(NSArray*)identifiers resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    // (WO-047) An empty list means "remove all" to the core: a bad argument rejects, never reaches it.
    // In DEBUG, RCTConvert turns a non-array into nil, so nil must reject too (index.js always sends an array).
    if (![identifiers isKindOfClass:[NSArray class]]) {
        reject(@"remove_geofences_error", @"removeGeofences: identifiers must be an Array", nil);
        return;
    }
    for (NSUInteger n = 0; n < identifiers.count; n++) {
        if (![identifiers[n] isKindOfClass:[NSString class]]) {
            reject(@"remove_geofences_error", [NSString stringWithFormat:@"removeGeofences: identifier at index %lu is not a String", (unsigned long)n], nil);
            return;
        }
    }
    [locationManager removeGeofences:identifiers success:^{
        resolve(@(YES));
    } failure:^(NSString* error) {
        reject(@"remove_geofences_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(getOdometer:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    NSNumber *distance = @([locationManager getOdometer]);
    resolve(distance);
}

RCT_EXPORT_METHOD(setOdometer:(double)value resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    TSCurrentPositionRequest *request = [TSCurrentPositionRequest requestWithSuccess:^(TSLocationEvent *event) {
        resolve([event toDictionary]);
    } failure:^(NSError *error) {
        reject(@"set_odometer_error", error.localizedDescription, error);
    }];
    [locationManager setOdometer:value request:request];
}

RCT_EXPORT_METHOD(destroyLocations:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    BOOL result = [locationManager destroyLocations];
    if (result) {
        resolve(@(YES));
    } else {
        reject(@"destroy_locations_error", @"Failed to destroy locations", nil);
    }
}

RCT_EXPORT_METHOD(destroyLocation:(NSString*)uuid resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager destroyLocation:uuid success:^{
        resolve(@(YES));
    } failure:^(NSString* error) {
        reject(@"destroy_location_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(getCount:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    int count = [locationManager getCount];
    if (count >= 0) {
        resolve(@(count));
    } else {
        reject(@"get_count_error", @"Unknown count error", nil);
    }
}

RCT_EXPORT_METHOD(insertLocation:(NSDictionary*)params resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager insertLocation: params success:^(NSString* uuid) {
        resolve(uuid);
    } failure:^(NSString* error) {
        reject(@"insert_location_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(getLog:(NSDictionary*)params resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    LogQuery *query = [[LogQuery alloc] initWithDictionary:params];
    [locationManager getLog:query success:^(NSString* log) {
        resolve(log);
    } failure:^(NSString* error) {
        reject(@"get_log_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(destroyLog:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    BOOL result = [locationManager destroyLog];
    if (result) {
        resolve(@(result));
    } else {
        reject(@"destroy_log_error", @"Failed to destroy log", nil);
    }
}

RCT_EXPORT_METHOD(emailLog:(NSString*)email query:(NSDictionary*)params resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    LogQuery *query = [[LogQuery alloc] initWithDictionary:params];
    [locationManager emailLog:email query:query success:^{
        resolve(@(YES));
    } failure:^(NSString* error) {
        reject(@"email_log_error", error, nil);
    }];
}

RCT_EXPORT_METHOD(uploadLog:(NSString*)url query:(NSDictionary*)params resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{

    
    LogQuery *query = [[LogQuery alloc] initWithDictionary:params];
    [locationManager uploadLog:url query:query success:^{
        resolve(@(YES));
    } failure:^(NSString* error) {
        reject(@"upload_log_error", error, nil);
    }];
}


RCT_EXPORT_METHOD(log:(NSString*)level
                  message:(NSString*)message
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager log:level message:message];
    resolve(@(YES));
}

RCT_EXPORT_METHOD(getSensors:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    NSDictionary *sensors = @{
        @"platform": @"ios",
        @"accelerometer": @([locationManager isAccelerometerAvailable]),
        @"gyroscope": @([locationManager isGyroAvailable]),
        @"magnetometer": @([locationManager isMagnetometerAvailable]),
        @"motion_hardware": @([locationManager isMotionHardwareAvailable])
    };
    resolve(sensors);
}

RCT_EXPORT_METHOD(getDeviceInfo:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    TSDeviceInfo *deviceInfo = [TSDeviceInfo sharedInstance];
    resolve([deviceInfo toDictionary:@"react-native"]);
}

RCT_EXPORT_METHOD(isPowerSaveMode:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    BOOL isPowerSaveMode = [locationManager isPowerSaveMode];
    resolve(@(isPowerSaveMode));
}

RCT_EXPORT_METHOD(isIgnoringBatteryOptimizations:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    resolve(@(NO));
}

RCT_EXPORT_METHOD(requestSettings:(NSDictionary*)args resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    reject(@"request_settings_error", @"No iOS Implementation", nil);
}

RCT_EXPORT_METHOD(showSettings:(NSDictionary*)args resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    reject(@"show_settings_error", @"No iOS Implementation", nil);
}

RCT_EXPORT_METHOD(getProviderState:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    TSProviderChangeEvent *event = [locationManager getProviderState];
    resolve([event toDictionary]);
}

RCT_EXPORT_METHOD(requestPermission:(NSString * _Nullable)permission resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    // (WO-007) permission ∈ @"location" | @"motion" | nil (nil = everything).
    [locationManager requestPermission:permission success:^(NSNumber *status) {
        resolve(status);
    } failure:^(NSNumber *status) {
        // The error code carries the bare AuthorizationStatus — the JavaScript layer
        // normalizes the rejection to that value (cross-platform contract).
        reject([status stringValue], [status stringValue], nil);
    }];
}

RCT_EXPORT_METHOD(requestTemporaryFullAccuracy:(NSString*)purpose resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    [locationManager requestTemporaryFullAccuracy:purpose success:^(NSInteger accuracyAuthorization) {
        resolve(@(accuracyAuthorization));
    } failure:^(NSError *error) {
        reject(@"request_full_accuracy_error", error.userInfo[@"NSDebugDescription"], error);
    }];
}

RCT_EXPORT_METHOD(getTransistorToken:(NSString*)orgname
                            username:(NSString*)username
                                 url:(NSString*)url
                             resolve:(RCTPromiseResolveBlock)resolve
                              reject:(RCTPromiseRejectBlock)reject)
{
    [TransistorAuthorizationToken findOrCreateWithOrg:orgname
                                             username:username
                                                 url:url
                                            framework:@"react-native"
                                              success:^(TransistorAuthorizationToken *token) {
        resolve([token toDictionary]);
    } failure:^(NSError *error) {
        // (WO-073) The HTTP status as the code, so the JavaScript can tell a 403 refusal from any other failure.
        reject([NSString stringWithFormat:@"%ld", (long)error.code], error.localizedDescription, error);
    }];
}

RCT_EXPORT_METHOD(destroyTransistorToken:(NSString*)url
                                 resolve:(RCTPromiseResolveBlock)resolve
                                  reject:(RCTPromiseRejectBlock)reject)
{
    [TransistorAuthorizationToken destroyWithUrl:url];
    resolve(@(YES));
}

RCT_EXPORT_METHOD(playSound:(NSString*)soundId resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject)
{
    NSInteger soundIdInt = [soundId integerValue];
    [locationManager playSound: soundIdInt];
    resolve(@(YES));
}

-(void) sendEvent:(NSString*)event body:(id)body
{
    [self sendEventWithName:event body:body];
}

- (void) startObserving {
    // TODO Could possibly execute [self registerEventListeners] here.
    [locationManager log:@"info" message:@"[RNBackgroundGeolocation startObserving]"];
}
- (void) stopObserving {
    // TODO Could possibly execute [locationManager removeListeners] here.
    [locationManager log:@"info" message:@"[RNBackgroundGeolocation stopObserving]"];
}

// (WO-245) Only what this instance opened.  -removeListeners clears the whole process, and after a reload the new
// module's listeners may already be there.
- (void)closeSubscriptions {
    [listenerTokens enumerateKeysAndObjectsUsingBlock:^(NSString *event, NSString *token, BOOL *stop) {
        [self->locationManager removeListener:event token:token];
    }];
    [listenerTokens removeAllObjects];
    for (NSNumber *watchId in watchIds) {
        [locationManager stopWatchPosition:watchId.integerValue];
    }
    [watchIds removeAllObjects];
}

// React Native is tearing this instance down (a reload).
- (void)invalidate
{
    [self closeSubscriptions];
    [super invalidate];
}

- (void)dealloc
{
    // Again: a ready() or watchPosition() already queued can run after -invalidate.
    [self closeSubscriptions];
    locationManager = nil;
}

#ifdef RCT_NEW_ARCH_ENABLED
- (std::shared_ptr<TurboModule>)getTurboModule:(const ObjCTurboModule::InitParams &)params
{
  return std::make_shared<NativeRNBackgroundGeolocationSpecJSI>(params);
}
#endif

@end

