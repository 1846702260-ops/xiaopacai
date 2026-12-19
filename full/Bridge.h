#import <UIKit/UIKit.h>
UIViewController * _Nonnull PacaiMakeController(void (^ _Nonnull open)(NSString * _Nonnull));
void PacaiReleaseController(UIViewController * _Nonnull controller);
