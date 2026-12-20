#import <UIKit/UIKit.h>
typedef NSDictionary<NSString *, id> * _Nonnull (^PacaiHandler)(NSDictionary<NSString *, id> * _Nonnull);
typedef UIViewController * _Nonnull (^PacaiContent)(void);
UIViewController * _Nonnull PacaiMakeController(PacaiContent _Nonnull content, PacaiHandler _Nonnull handle);
void PacaiReleaseController(UIViewController * _Nonnull controller);
