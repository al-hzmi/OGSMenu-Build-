// OGS59 — compact in-app controls. No UIAlert, text field, keyboard or
// notification banner is needed for ordinary timer actions.
// Real Photon reference-time remains the only clock changed.
- (UIButton *)ogs59ClockButton:(CGRect)frame title:(NSString *)title
                    secondary:(BOOL)secondary selector:(SEL)selector {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.frame = frame;
    button.backgroundColor = secondary ?
        [UIColor colorWithRed:0.15 green:0.20 blue:0.26 alpha:1.0] :
        [UIColor colorWithRed:0.05 green:0.49 blue:0.52 alpha:1.0];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[UIColor colorWithRed:0.95 green:0.98 blue:0.99 alpha:1]
                forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
    button.titleLabel.adjustsFontSizeToFitWidth = YES;
    button.titleLabel.minimumScaleFactor = 0.85;
    button.layer.cornerRadius = 8.0;
    button.layer.borderWidth = 0.5;
    button.layer.borderColor = [UIColor colorWithWhite:0.72 alpha:0.2].CGColor;
    [button addTarget:self action:selector forControlEvents:UIControlEventTouchUpInside];
    button.accessibilityHint = @"يُغيّر مؤقت الجولة الحقيقي عبر Photon";
    return button;
}

- (void)setupInstantClockPanel:(UIWindow *)window {
    const CGFloat width = 286.0, height = 186.0;
    CGFloat maxX = MAX(0., CGRectGetWidth(window.bounds) - width - 4.);
    CGFloat maxY = MAX(0., CGRectGetHeight(window.bounds) - height - 4.);
    CGFloat x = MIN(maxX, 374.0);
    CGFloat y = MIN(maxY, 72.0);
    NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
    NSNumber *storedX = [prefs objectForKey:@"OGS59.ClockPanelX"];
    NSNumber *storedY = [prefs objectForKey:@"OGS59.ClockPanelY"];
    if (storedX && storedY) {
        x = MIN(maxX, MAX(0.0, storedX.doubleValue * maxX));
        y = MIN(maxY, MAX(0.0, storedY.doubleValue * maxY));
    }
    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(x, y, width, height)];
    panel.hidden = YES;
    panel.backgroundColor = [UIColor colorWithRed:0.07 green:0.09 blue:0.13 alpha:0.97];
    panel.layer.cornerRadius = 13.0;
    panel.layer.borderWidth = 1.0;
    panel.layer.borderColor = [UIColor colorWithRed:0.19 green:0.38 blue:0.43 alpha:0.8].CGColor;
    panel.layer.shadowColor = UIColor.blackColor.CGColor;
    panel.layer.shadowOpacity = 0.22;
    panel.layer.shadowRadius = 13.0;
    panel.layer.shadowOffset = CGSizeMake(0, 5);
    self.instantClockPanel = panel;

    UILabel *heading = [[UILabel alloc] initWithFrame:CGRectMake(11, 6, 104, 25)];
    heading.text = @"وقت الجولة";
    heading.textColor = [UIColor colorWithRed:.89 green:.94 blue:.97 alpha:1];
    heading.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold];
    [panel addSubview:heading];

    self.instantClockValue = [[UILabel alloc] initWithFrame:CGRectMake(114, 5, 113, 27)];
    self.instantClockValue.text = @"--:--";
    self.instantClockValue.textColor = [UIColor colorWithRed:.40 green:.92 blue:.82 alpha:1];
    self.instantClockValue.font = [UIFont monospacedDigitSystemFontOfSize:20
                                                    weight:UIFontWeightSemibold];
    self.instantClockValue.textAlignment = NSTextAlignmentCenter;
    [panel addSubview:self.instantClockValue];

    UIButton *close = [self ogs59ClockButton:CGRectMake(248, 5, 29, 27)
                                        title:@"×" secondary:YES
                                     selector:@selector(closeInstantClock:)];
    close.titleLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightMedium];
    [panel addSubview:close];

    // Drag using the header only; all quick action buttons remain reliable.
    UIView *drag = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 108, 34)];
    drag.backgroundColor = UIColor.clearColor;
    [drag addGestureRecognizer:[[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(dragInstantClock:)]];
    [panel addSubview:drag];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(10, 38, 266, 0.5)];
    line.backgroundColor = [UIColor colorWithWhite:1 alpha:0.14];
    [panel addSubview:line];

    NSArray<NSString *> *steps = @[@"−5د", @"−1د", @"−30ث", @"+30ث", @"+1د", @"+5د"];
    const NSInteger seconds[] = {-300, -60, -30, 30, 60, 300};
    for (NSInteger i = 0; i < 6; ++i) {
        UIButton *b = [self ogs59ClockButton:CGRectMake(8 + 46*i, 46, 42, 31)
                                        title:steps[i] secondary:YES
                                     selector:@selector(ogs59QuickSeek:)];
        b.tag = seconds[i];
        [panel addSubview:b];
    }

    UILabel *presets = [[UILabel alloc] initWithFrame:CGRectMake(8, 82, 260, 13)];
    presets.text = @"الوقت المتبقي";
    presets.font = [UIFont systemFontOfSize:9 weight:UIFontWeightMedium];
    presets.textColor = [UIColor colorWithWhite:0.66 alpha:1.0];
    [panel addSubview:presets];

    NSMutableArray<UIButton *> *targetButtons = [NSMutableArray array];
    NSArray<NSString *> *times = @[@"00:30", @"01:00", @"02:00", @"05:00"];
    const NSInteger targets[] = {30, 60, 120, 300};
    for (NSInteger i = 0; i < 4; ++i) {
        UIButton *b = [self ogs59ClockButton:CGRectMake(8 + 69*i, 97, 65, 30)
                                        title:times[i] secondary:YES
                                     selector:@selector(ogs59QuickTarget:)];
        b.tag = targets[i];
        [panel addSubview:b];
        [targetButtons addObject:b];
    }
    self.instantClockTargets = [targetButtons copy];

    NSArray<NSString *> *rates = @[@"×0.5", @"×1", @"×2"];
    const NSInteger rateTags[] = {5, 10, 20};
    NSMutableArray<UIButton *> *rateButtons = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; ++i) {
        UIButton *b = [self ogs59ClockButton:CGRectMake(8 + 92*i, 134, 88, 29)
                                        title:rates[i] secondary:i != 1
                                     selector:@selector(ogs59QuickRate:)];
        b.tag = rateTags[i];
        [panel addSubview:b];
        [rateButtons addObject:b];
    }
    self.instantClockRates = [rateButtons copy];

    self.instantClockStatus = [[UILabel alloc] initWithFrame:CGRectMake(9, 167, 268, 15)];
    self.instantClockStatus.text = @"التعديلات للهوست · لا يلزم إخفاء أو إغلاق الروم";
    self.instantClockStatus.textColor = [UIColor colorWithWhite:0.65 alpha:1];
    self.instantClockStatus.textAlignment = NSTextAlignmentCenter;
    self.instantClockStatus.font = [UIFont systemFontOfSize:9.0 weight:UIFontWeightRegular];
    self.instantClockStatus.adjustsFontSizeToFitWidth = YES;
    self.instantClockStatus.minimumScaleFactor = 0.85;
    [panel addSubview:self.instantClockStatus];

    [self.containerView addSubview:panel];
    self.containerView.roundClockPanel = panel;
}

- (void)openInstantClock:(UIButton *)sender {
    (void)sender;
    self.instantClockPanel.hidden = !self.instantClockPanel.hidden;
    if (!self.instantClockPanel.hidden) {
        self.menuPanel.hidden = YES;  // one compact panel on screen at once
        [self.containerView bringSubviewToFront:self.instantClockPanel];
    }
    [self refreshInstantClock];
}
- (void)closeInstantClock:(UIButton *)sender {
    (void)sender;
    self.instantClockPanel.hidden = YES;
}
- (void)dragInstantClock:(UIPanGestureRecognizer *)pan {
    UIView *p = self.instantClockPanel, *parent = self.containerView;
    if (!p || !parent) return;
    const CGPoint move = [pan translationInView:parent];
    const CGFloat maxX = MAX(0, CGRectGetWidth(parent.bounds) -
                              CGRectGetWidth(p.bounds) - 4);
    const CGFloat maxY = MAX(0, CGRectGetHeight(parent.bounds) -
                              CGRectGetHeight(p.bounds) - 4);
    CGRect f = p.frame;
    f.origin.x = MIN(maxX, MAX(0, f.origin.x + move.x));
    f.origin.y = MIN(maxY, MAX(0, f.origin.y + move.y));
    p.frame = f;
    [pan setTranslation:CGPointZero inView:parent];
    if (pan.state == UIGestureRecognizerStateEnded) {
        NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
        [prefs setDouble:maxX ? f.origin.x / maxX : 0. forKey:@"OGS59.ClockPanelX"];
        [prefs setDouble:maxY ? f.origin.y / maxY : 0. forKey:@"OGS59.ClockPanelY"];
    }
}
- (void)ogs59QuickSeek:(UIButton *)sender {
    if (OGS59QueueClockAction((int32_t)sender.tag, false)) {
        self.instantClockStatus.text = [NSString stringWithFormat:
            @"%+ld ثانية · طلب تعديل مُجمّع", (long)sender.tag];
    } else {
        self.instantClockStatus.text = @"التعديل يحتاج أن تكون هوست الغرفة";
    }
}
- (void)ogs59QuickTarget:(UIButton *)sender {
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    ogs57::Clock sample;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor != master ||
        !OGS57GetSample(room, actor, &sample)) {
        self.instantClockStatus.text = @"الوقت الأصلي غير مقروء؛ استخدم + أو −";
        return;
    }
    if (OGS59QueueClockAction((int32_t)sender.tag, true)) {
        self.instantClockStatus.text = [NSString stringWithFormat:
            @"الهدف %02ld:%02ld · قيد المزامنة",
            (long)(sender.tag / 60), (long)(sender.tag % 60)];
    }
}
- (void)ogs59QuickRate:(UIButton *)sender {
    const double rate = (double)sender.tag / 10.0;
    if (rate == 1.0) {
        OGS57DisableRate();
        self.instantClockStatus.text = @"تم إيقاف تصحيحات السرعة";
        [self refreshInstantClock];
        return;
    }
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor != master) {
        self.instantClockStatus.text = @"تغيير السرعة يحتاج هوست الغرفة";
        return;
    }
    ogs57::Clock sample;
    const bool sampled = OGS57GetSample(room, actor, &sample);
    // Without a live sample, corrections are deliberately short-lived and
    // approximate. This value is an execution limit, NOT claimed game time.
    const double rateSafetyBudget = sampled ? sample.displayedRemaining : 60.0;
    if (rateSafetyBudget < 35) {
        self.instantClockStatus.text = @"وقت الجولة قريب من النهاية؛ وضع السرعة غير متاح";
        return;
    }
    const double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gStateLock);
    gOGS57Rate = rate;
    gOGS57RateRoom = room;
    gOGS57RateActor = actor;
    gOGS57RateEnabledAt = now;
    gOGS57RateLastTickAt = now;
    gOGS57RateLastRequestAt = 0.;
    gOGS57RateAttempts = 0;
    gOGS57RateAwaiting = false;
    gOGS57RateRemainingEstimate = rateSafetyBudget;
    os_unfair_lock_unlock(&gStateLock);
    self.instantClockStatus.text = sampled ?
        @"سرعة تقريبية · تحديث كل 10 ثوانٍ" :
        @"سرعة تقريبية · وضع احتياطي قصير دون قراءة حية";
    [self refreshInstantClock];
}
- (void)refreshInstantClock {
    if (!self.instantClockPanel || self.instantClockPanel.hidden) return;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    const bool masterOk = OGSReadAutoRoom(&room, &actor, &master) &&
                          actor > 0 && actor == master;
    ogs57::Clock sample;
    const bool measured = masterOk && OGS57GetSample(room, actor, &sample);
    if (measured) {
        const NSInteger seconds = MAX(0, MIN(1799,
            (NSInteger)ceil(sample.displayedRemaining)));
        self.instantClockValue.text = [NSString stringWithFormat:@"%02ld:%02ld",
            (long)(seconds/60), (long)(seconds%60)];
    } else {
        // Never show an invented timer value to make a button look functional.
        self.instantClockValue.text = @"--:--";
    }
    // A verified live clock sample is required for exact-target presets.
    // Relative quick actions remain usable with no sample.
    for (UIButton *b in self.instantClockTargets) {
        b.enabled = measured;
        b.alpha = measured ? 1.0 : 0.45;
    }
    double rate = 1.0;
    os_unfair_lock_lock(&gStateLock);
    rate = gOGS57Rate;
    os_unfair_lock_unlock(&gStateLock);
    for (UIButton *b in self.instantClockRates) {
        const bool selected = std::fabs(rate - b.tag/10.0) < 0.02;
        b.backgroundColor = selected ?
            [UIColor colorWithRed:0.05 green:0.49 blue:0.52 alpha:1] :
            [UIColor colorWithRed:0.15 green:0.20 blue:0.26 alpha:1];
    }
    const uint32_t status = __atomic_load_n(&gOGS56RoundStatus, __ATOMIC_ACQUIRE);
    if (!masterOk) {
        self.instantClockStatus.text = @"لا تملك الهوست حاليًا — الأزرار لا ترسل تعديلًا";
    } else if (status == 3) {
        self.instantClockStatus.text = @"الطلب ألغي: تغيّر الهوست أو الغرفة";
    } else if (status == 4 || status == 5 || status == 7 || status == 8) {
        self.instantClockStatus.text = @"لم يكتمل التعديل؛ اختبر أزرار + / −";
    } else if (status == 6) {
        self.instantClockStatus.text = @"القيمة ظهرت محليًا في خصائص Photon";
    } else if (status == 2) {
        self.instantClockStatus.text = @"إرسال التعديل · بانتظار مزامنة Photon";
    }
}
