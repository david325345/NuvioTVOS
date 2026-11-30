#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// SkyStream's CloudStream engine, running in the embedded OpenJDK Zero VM.
///
/// Adapted from SkyStream's packages/cs3_engine/ios/Classes/Cs3EnginePlugin.m (GPL-3.0),
/// without Flutter: the same VM start, the same worker threads and the same JSON protocol
/// (`{"id", "method", "params"}` in, `{"id", "result"}` or `{"id", "error"}` out).
@interface CS3Engine : NSObject

/// `engineDir` holds the engine's jars; `dataDir` is where the engine keeps its data
/// (converted plugins, plugin settings).
- (instancetype)initWithEngineDir:(NSString *)engineDir dataDir:(NSString *)dataDir;

/// Sends one JSON request. The VM starts with the first one. `completion` gets the JSON
/// response on the main queue.
- (void)send:(NSString *)request completion:(void (^)(NSString *response))completion;

/// The engine's events (JSON lines with an "event" key), on the main queue.
@property(nonatomic, copy, nullable) void (^onEvent)(NSString *event);

@end

NS_ASSUME_NONNULL_END
