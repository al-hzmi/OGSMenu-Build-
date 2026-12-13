// OGS57 real multiplayer round-clock controls. One shared Photon room
// property is the only authority path; never display a fake local countdown.
- (NSInteger)ogs57ParseTime:(NSString *)raw {
    NSString *s = [raw stringByTrimmingCharactersInSet:
                   NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSArray<NSString *> *parts = [s componentsSeparatedByString:@":"];
    if (parts.count != 2 || !parts[0].length || !parts[1].length ||
        parts[0].length > 2 || parts[1].length > 2) return -1;
    NSCharacterSet *bad = NSCharacterSet.decimalDigitCharacterSet.invertedSet;
    if ([parts[0] rangeOfCharacterFromSet:bad].location != NSNotFound ||
        [parts[1] rangeOfCharacterFromSet:bad].location != NSNotFound)
        return -1;
    NSInteger minutes = parts[0].integerValue, seconds = parts[1].integerValue;
    if (minutes > 29 || seconds > 59) return -1;
    NSInteger total = minutes * 60 + seconds;
    return total >= 0 && total <= 1799 ? total : -1;
}
- (NSString *)ogs57FormatSeconds:(NSInteger)seconds {
    NSInteger safe = MAX(0, MIN(1799, seconds));
    return [NSString stringWithFormat:@"%02ld:%02ld",
        (long)(safe / 60), (long)(safe % 60)];
}

- (BOOL)ogs57PrivateAuthority:(uintptr_t *)roomOut actor:(int32_t *)actorOut {
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    uint8_t isOpen = 1, visible = 1;
    const bool allowed = OGSReadAutoRoom(&room, &actor, &master) &&
        room && actor > 0 && master == actor &&
        OGSReadMemory(room + 0x38u, &isOpen, sizeof(isOpen)) &&
        OGSReadMemory(room + 0x39u, &visible, sizeof(visible)) &&
        !isOpen;
    if (allowed) {
        if (roomOut) *roomOut = room;
        if (actorOut) *actorOut = actor;
    }
    return allowed;
}

- (void)ogs57QueueAction:(NSInteger)mode value:(double)value
                 reading:(double)manualRemaining {
    uintptr_t room = 0;
    int32_t actor = 0;
    if (![self ogs57PrivateAuthority:&room actor:&actor]) {
        [self showQuickNotice:@"يلزم أن تكون الهوست والروم مغلقًا أمام الدخول الجديد"];
        return;
    }
    if (!std::isfinite(value) || (mode == 3 &&
        (!std::isfinite(manualRemaining) || manualRemaining < 5.0 ||
         manualRemaining > 1799.0))) {
        [self showQuickNotice:@"الوقت المدخل غير صحيح"]; return;
    }
    const double now = CFAbsoluteTimeGetCurrent();
    bool queued = false, busy = false, cooldown = false;
    OGS57DisableRate(); // Manual actions take precedence and stop rate mode.
    os_unfair_lock_lock(&gStateLock);
    busy = __atomic_load_n(&gOGS56RoundPending, __ATOMIC_ACQUIRE);
    cooldown = gOGS56LastQueueAt > 0.0 && now - gOGS56LastQueueAt < 8.0;
    if (!busy && !cooldown) {
        gOGS56RoundRoom = room;
        gOGS56RoundActor = actor;
        gOGS56AddedSeconds = mode == 0 ? (int32_t)value : 0;
        gOGS57ClockRequestMode = (int32_t)mode;
        gOGS57ClockRequestValue = value;
        gOGS57ClockManualReading = manualRemaining;
        gOGS57ClockQueuedAt = now;
        gOGS56LastQueueAt = now;
        __atomic_store_n(&gOGS56RoundStatus, 1u, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS56RoundPending, 1u, __ATOMIC_RELEASE);
        queued = true;
    }
    os_unfair_lock_unlock(&gStateLock);
    if (!queued) {
        [self showQuickNotice:busy ? @"فيه طلب توقيت قيد التنفيذ" :
            @"انتظر 8 ثوانٍ بين تعديل وقت الجولة"];
    } else {
        [self showQuickNotice:@"أُرسل طلب لضبط مؤقت الجولة الأصلي، تحقق من العداد"];
    }
}
- (void)ogs57ShowChanges:(BOOL)add {
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) return;
    NSString *title = add ? @"زيادة وقت الجولة" : @"تقليل وقت الجولة";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
        message:@"القيمة تُضاف أو تُخصم من مؤقت الجولة الأصلي عند الجميع بعد قبول Photon."
        preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray<NSNumber *> *numbers = add ?
        @[@30, @60, @180, @300, @600, @900] :
        @[@(-30), @(-60), @(-180), @(-300), @(-600)];
    NSArray<NSString *> *captions = add ?
        @[@"+30 ثانية", @"+دقيقة", @"+3 دقائق", @"+5 دقائق", @"+10 دقائق", @"+15 دقيقة"] :
        @[@"−30 ثانية", @"−دقيقة", @"−3 دقائق", @"−5 دقائق", @"−10 دقائق"];
    for (NSUInteger i = 0; i < numbers.count; ++i) {
        const int value = numbers[i].intValue;
        [alert addAction:[UIAlertAction actionWithTitle:captions[i]
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                [self ogs57QueueAction:0 value:value reading:0.0];
            }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *pop = alert.popoverPresentationController;
    if (pop) { pop.sourceView = self.menuPanel; pop.sourceRect = self.menuPanel.bounds; }
    [root presentViewController:alert animated:YES completion:nil];
}

- (void)ogs57ShowExactTime {
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) return;
    uintptr_t room = 0;
    int32_t actor = 0;
    ogs57::Clock sample;
    const bool autoObserved = [self ogs57PrivateAuthority:&room actor:&actor] &&
        OGS57GetSample(room, actor, &sample);
    NSString *currentText = autoObserved ?
        [self ogs57FormatSeconds:(NSInteger)ceil(sample.displayedRemaining)] : @"";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"تحديد الوقت المتبقي"
        message:autoObserved ?
            @"وقت الجولة المقروء من اللعبة مبدئيًا؛ صححه إذا اختلف عن العداد بالأعلى. اختر الوقت النهائي." :
            @"اكتب الوقت الظاهر الآن بالأعلى، ثم الوقت المطلوب. لا يُستخدم أي مؤقت مستقل."
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"الحالي 02:57";
        f.text = currentText;
        f.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"المطلوب 00:30";
        f.text = @"01:00";
        f.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"تطبيق" style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *a) {
            NSInteger current = [self ogs57ParseTime:alert.textFields[0].text ?: @""];
            NSInteger target = [self ogs57ParseTime:alert.textFields[1].text ?: @""];
            if (current < 5 || target < 5) {
                [self showQuickNotice:@"الوقت يجب أن يكون 00:05 إلى 29:59 بالشكل 02:57"];
                return;
            }
            // Use exact live model when an observed sample exists. Otherwise
            // a documented human-reading fallback adjusts the shared key.
            ogs57::Clock freshSample;
            const bool fresh = autoObserved &&
                OGS57GetSample(room, actor, &freshSample);
            if (fresh && llabs((long long)current -
                               (long long)llround(freshSample.displayedRemaining)) <= 3)
                [self ogs57QueueAction:1 value:(double)target reading:0.0];
            else
                [self ogs57QueueAction:3 value:(double)target
                                  reading:(double)current];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    [root presentViewController:alert animated:YES completion:nil];
}

- (void)ogs57EnableRate:(double)rate initialRemaining:(double)remaining {
    uintptr_t room = 0;
    int32_t actor = 0;
    if (![self ogs57PrivateAuthority:&room actor:&actor] ||
        !ogs57::supportedRate(rate) || rate == 1.0 ||
        !std::isfinite(remaining) || remaining < 35.0 ||
        remaining > 1799.0) {
        [self showQuickNotice:@"وقت غير كافٍ أو لا تملك الهوست؛ اضبط وقت الجولة أولًا"];
        return;
    }
    const double now = CFAbsoluteTimeGetCurrent();
    bool cooling = false;
    os_unfair_lock_lock(&gStateLock);
    cooling = __atomic_load_n(&gOGS56RoundPending, __ATOMIC_ACQUIRE) ||
        (gOGS56LastQueueAt > 0. && now - gOGS56LastQueueAt < 8.);
    if (!cooling) {
        gOGS57Rate = rate;
        gOGS57RateRoom = room;
        gOGS57RateActor = actor;
        gOGS57RateEnabledAt = now;
        gOGS57RateLastTickAt = now;
        gOGS57RateLastRequestAt = 0.0;
        gOGS57RateAttempts = 0;
        gOGS57RateAwaiting = false;
        gOGS57RateRemainingEstimate = remaining;
    }
    os_unfair_lock_unlock(&gStateLock);
    if (cooling) { [self showQuickNotice:@"انتظر انتهاء تغيير التوقيت السابق"]; return; }
    [self showQuickNotice:rate == 2.0 ?
        @"تسريع ×2 تقريبي؛ تصحيح الشبكة كل 10 ثوانٍ" :
        @"إبطاء ×0.5 تقريبي؛ تصحيح الشبكة كل 10 ثوانٍ"];
}
- (void)ogs57SelectRate:(double)rate {
    if (std::fabs(rate - 1.0) < 0.00001) {
        OGS57DisableRate();
        [self showQuickNotice:@"تم إيقاف تصحيحات السرعة، وعاد عدّ الجولة الطبيعي"];
        return;
    }
    uintptr_t room = 0;
    int32_t actor = 0;
    if (![self ogs57PrivateAuthority:&room actor:&actor]) {
        [self showQuickNotice:@"السرعة تتطلب هوست الروم المغلق أمام الدخول"]; return;
    }
    ogs57::Clock sample;
    if (OGS57GetSample(room, actor, &sample)) {
        [self ogs57EnableRate:rate
              initialRemaining:(double)sample.displayedRemaining];
        return;
    }
    // Built-in fallback: no claim that a missing Unity FixedUpdate hook
    // measured real time. User supplies the visible green clock explicitly.
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) {
        [self showQuickNotice:@"أغلق النافذة ثم اضبط سرعة الجولة"]; return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"بدء سرعة الجولة"
        message:@"تعذرت قراءة المؤقت تلقائيًا. أدخل الوقت الأخضر الظاهر بالأعلى الآن (الدقة تقريبية)."
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"02:57";
        f.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"ابدأ"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            NSInteger left = [self ogs57ParseTime:alert.textFields[0].text ?: @""];
            if (left < 35) {
                [self showQuickNotice:@"يلزم بقاء 00:35 على الأقل لتفعيل سرعة الجولة"];
                return;
            }
            [self ogs57EnableRate:rate initialRemaining:(double)left];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    [root presentViewController:alert animated:YES completion:nil];
}

- (void)ogs57ShowRate {
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"سرعة عدّ الجولة"
        message:@"التسريع/الإبطاء تقريبيان ويظهران كتصحيحات كل 10 ثوانٍ على الأجهزة الأصلية؛ يتوقفان بعد 24 تعديلًا أو 5 دقائق."
        preferredStyle:UIAlertControllerStyleActionSheet];
    [alert addAction:[UIAlertAction actionWithTitle:@"إبطاء ×0.5"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [self ogs57SelectRate:0.5];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"طبيعي ×1 — إيقاف"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [self ogs57SelectRate:1.0];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"تسريع ×2"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [self ogs57SelectRate:2.0];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *pop = alert.popoverPresentationController;
    if (pop) { pop.sourceView = self.menuPanel; pop.sourceRect = self.menuPanel.bounds; }
    [root presentViewController:alert animated:YES completion:nil];
}

- (void)promptPrivateRoundExtension:(UIButton *)sender {
    (void)sender;
    if (![self ogs57PrivateAuthority:nullptr actor:nullptr]) {
        [self showQuickNotice:@"لازم تكون الهوست وتغلق الدخول؛ الإخفاء غير مطلوب"];
        return;
    }
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"التحكم بمؤقت الجولة الحقيقي"
        message:@"غيّر وقت الجولة عند الموجودين بالروم بعد إغلاق الدخول الجديد. لا حاجة لإخفاء الروم."
        preferredStyle:UIAlertControllerStyleActionSheet];
    [alert addAction:[UIAlertAction actionWithTitle:@"تحديد وقت متبقٍ (00:30 أو 02:00)"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self ogs57ShowExactTime]; });
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"➕ زيادة الوقت"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self ogs57ShowChanges:YES]; });
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"➖ تقليل الوقت"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self ogs57ShowChanges:NO]; });
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"سرعة العد ×0.5 / ×1 / ×2"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self ogs57ShowRate]; });
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *pop = alert.popoverPresentationController;
    if (pop) { pop.sourceView = self.menuPanel; pop.sourceRect = self.menuPanel.bounds; }
    [root presentViewController:alert animated:YES completion:nil];
}

- (void)updatePrivateRoundExtensionNotice {
    static uint32_t lastStatus = 0;
    static uint32_t lastRateStop = 0;
    const uint32_t status = __atomic_load_n(&gOGS56RoundStatus, __ATOMIC_ACQUIRE);
    const uint32_t rateStopped = __atomic_load_n(&gOGS57RateStopped, __ATOMIC_ACQUIRE);
    if (rateStopped != lastRateStop) {
        lastRateStop = rateStopped;
        // Explicit taps may also increment this, but never claim a cause.
    }
    if (lastStatus == status) return;
    lastStatus = status;
    double rate = 1.0;
    os_unfair_lock_lock(&gStateLock);
    rate = gOGS57Rate;
    os_unfair_lock_unlock(&gStateLock);
    if (rate != 1.0 && (status == 2u || status == 6u)) return;
    switch (status) {
        case 2: [self showQuickNotice:@"طلب وقت الجولة مُرسل؛ قبول الخادم غير مثبت بعد"]; break;
        case 3: [self showQuickNotice:@"لم ينفذ: الروم تغيّر أو فقدت الهوست"]; break;
        case 4: [self showQuickNotice:@"دوال اللعبة غير متطابقة؛ أُلغي التعديل"]; break;
        case 5: [self showQuickNotice:@"لم تُقرأ قيمة مؤقت الجولة؛ أُلغي التعديل"]; break;
        case 6: [self showQuickNotice:@"ظهر الوقت الجديد محليًا؛ قارنه بجهاز صاحبك"]; break;
        case 7: [self showQuickNotice:@"الوقت المقروء غير متطابق؛ جرّب ضبط الحالي والهدف يدويًا"]; break;
        case 8: [self showQuickNotice:@"رفض ضبط الوقت لحماية الجولة؛ جرّب قيمة أخرى"]; break;
        default: break;
    }
}
