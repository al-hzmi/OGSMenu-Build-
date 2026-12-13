// OGS56 actual in-game round-clock extension controls. This replaces the
// previously misleading independent OGS55 countdown overlay.
- (void)promptPrivateRoundExtension:(UIButton *)sender {
    (void)sender;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    uint8_t isOpen = 1, isVisible = 1;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor <= 0 || master != actor ||
        !OGSReadMemory(room + 0x38u, &isOpen, sizeof(isOpen)) ||
        !OGSReadMemory(room + 0x39u, &isVisible, sizeof(isVisible))) {
        [self showQuickNotice:@"تغيير الجولة يحتاج أن تكون هوست الروم"]; return;
    }
    if (isOpen || isVisible) {
        [self showQuickNotice:@"أخفِ الروم وأغلق الدخول أولًا، ثم جرّب التمديد"]; return;
    }

    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) {
        [self showQuickNotice:@"أغلق النافذة الأخرى قبل تغيير وقت الجولة"]; return;
    }

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"تمديد الجولة الحقيقية"
        message:@"يغيّر مرجع مؤقت الجولة في خصائص Photon للروم المخفي والمغلق فقط. التحقق من ظهور التغيير عند أصحابك مطلوب."
        preferredStyle:UIAlertControllerStyleAlert];
    NSArray<NSNumber *> *values = @[@60, @180, @300, @600, @900];
    NSArray<NSString *> *titles = @[@"+ دقيقة", @"+ 3 دقائق",
                                   @"+ 5 دقائق", @"+ 10 دقائق", @"+ 15 دقيقة"];
    for (NSUInteger i = 0; i < values.count; ++i) {
        const int32_t seconds = values[i].intValue;
        [alert addAction:[UIAlertAction actionWithTitle:titles[i]
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                uintptr_t currentRoom = 0;
                int32_t currentActor = 0, currentMaster = 0;
                uint8_t openNow = 1, visibleNow = 1;
                if (!OGSReadAutoRoom(&currentRoom, &currentActor, &currentMaster) ||
                    currentRoom != room || currentActor != actor ||
                    currentMaster != currentActor ||
                    !OGSReadMemory(currentRoom + 0x38u, &openNow, sizeof(openNow)) ||
                    !OGSReadMemory(currentRoom + 0x39u, &visibleNow, sizeof(visibleNow)) ||
                    openNow || visibleNow) {
                    [self showQuickNotice:@"تغير الروم أو الصلاحية؛ ألغي التمديد"];
                    return;
                }
                const double now = CFAbsoluteTimeGetCurrent();
                bool busy = false, cooldown = false;
                os_unfair_lock_lock(&gStateLock);
                busy = __atomic_load_n(&gOGS56RoundPending, __ATOMIC_ACQUIRE);
                cooldown = gOGS56LastQueueAt > 0. && now - gOGS56LastQueueAt < 12.;
                if (!busy && !cooldown) {
                    gOGS56RoundRoom = room;
                    gOGS56RoundActor = actor;
                    gOGS56AddedSeconds = seconds;
                    gOGS56LastQueueAt = now;
                    __atomic_store_n(&gOGS56RoundStatus, 1u, __ATOMIC_RELEASE);
                    __atomic_store_n(&gOGS56RoundPending, 1u, __ATOMIC_RELEASE);
                }
                os_unfair_lock_unlock(&gStateLock);
                if (busy || cooldown) {
                    [self showQuickNotice:busy ? @"طلب تمديد سابق قيد التنفيذ" :
                        @"انتظر 12 ثانية بين تعديلات الجولة"];
                    return;
                }
                [self showQuickNotice:@"أُدرج طلب تمديد الجولة؛ تحقق من المؤقت الأصلي بعد وصول التحديث"];
            }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    [root presentViewController:alert animated:YES completion:nil];
}

- (void)updatePrivateRoundExtensionNotice {
    static uint32_t lastStatus = 0;
    const uint32_t status = __atomic_load_n(&gOGS56RoundStatus, __ATOMIC_ACQUIRE);
    if (lastStatus == status) return;
    lastStatus = status;
    switch (status) {
        case 2: [self showQuickNotice:@"أُرسل طلب وقت الجولة؛ لم يؤكد الخادم قبوله بعد"]; break;
        case 3: [self showQuickNotice:@"رُفض التمديد: الغرفة ليست خاصة أو لست الهوست"]; break;
        case 4: [self showQuickNotice:@"مسار التوقيت غير متوافق مع هذا الإصدار"]; break;
        case 5: [self showQuickNotice:@"تعذرت قراءة توقيت الجولة الأصلي؛ لم يتغير شيء"]; break;
        case 6: [self showQuickNotice:@"رُصد المرجع الجديد محليًا؛ افحص مؤقت صاحبك"]; break;
        default: break;
    }
}
