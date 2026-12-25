#ifndef CS_PATHS_H
#define CS_PATHS_H

#import <Foundation/Foundation.h>

#if defined(CS_ROOTHIDE) && CS_ROOTHIDE
#import <roothide.h>
#define CS_ROOT_PATH_NS(p) jbroot(p)
#define CS_ROOT_PATH_C(p)  jbroot(p)
#define CS_SCHEME_NAME     @"roothide"
#else
#import <rootless.h>
#define CS_ROOT_PATH_NS(p) ROOT_PATH_NS(p)
#define CS_ROOT_PATH_C(p)  ROOT_PATH(p)
#define CS_SCHEME_NAME     @"rootless"
#endif

static inline NSString *CSPrefsFilePath(void) {
    return CS_ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.carsplit.tweak.plist");
}

static inline NSString *CSCommandFilePath(void) {
    return CS_ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.carsplit.tweak.cmd.plist");
}

static inline NSString *CSStatusFilePath(void) {
    return CS_ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.carsplit.tweak.status.plist");
}

static inline NSString *CSHostStateFilePath(void) {
    return CS_ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.carsplit.tweak.hosts.plist");
}

#endif
