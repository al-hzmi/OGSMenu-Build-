// OGS55 local-only timer UI. Included INSIDE @implementation OGSModMenu.
// This intentionally never calls a game method or writes Photon properties.
- (void)setupLocalTimerPanel:(UIWindow *)gw {
    UIColor *dark = [UIColor colorWithRed:0.22 green:0.23 blue:0.28 alpha:1.0];
    UIColor *accent = [UIColor colorWithRed:0.14 green:0.42 blue:0.72 alpha:1.0];
    const CGFloat padW = 222.0, padH = 102.0;
    CGFloat maxX = MAX(0.0, CGRectGetWidth(gw.bounds) - padW - 4.0);
    CGFloat maxY = MAX(0.0, CGRectGetHeight(gw.bounds) - padH - 4.0);
    CGFloat x = MIN(maxX, 92.0);
    CGFloat y = MIN(maxY, 24.0);
    NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
    NSNumber *savedX = [prefs objectForKey:@"ogs55.timerX"];
    NSNumber *savedY = [prefs objectForKey:@"ogs55.timerY"];
    if (savedX && savedY) {
        x = MIN(maxX, MAX(0.0, savedX.doubleValue * maxX));
        y = MIN(maxY, MAX(0.0, savedY.doubleValue * maxY));
    }

    self.localTimerPanel = [[UIView alloc] initWithFrame:CGRectMake(x, y, padW, padH)];
    self.localTimerPanel.hidden = YES;
    self.localTimerPanel.backgroundColor = [UIColor colorWithWhite:0.07 alpha:0.93];
    self.localTimerPanel.layer.cornerRadius = 10.0;
    self.localTimerPanel.layer.borderWidth = 1.0;
    self.localTimerPanel.layer.borderColor = [UIColor colorWithWhite:0.6 alpha:0.5].CGColor;

    self.localTimerValueButton = [self makeBtn:CGRectMake(5, 4, 96, 25)
        title:@"⏱ 05:00" bg:accent action:@selector(promptLocalTimerValue:)];
    [self.localTimerPanel addSubview:self.localTimerValueButton];
    UIButton *grip = [self makeBtn:CGRectMake(141, 4, 42, 25)
        title:@"⋮⋮" bg:dark action:@selector(noopLocalTimerGrip:)];
    [grip addGestureRecognizer:[[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(moveLocalTimerPanel:)]];
    [self.localTimerPanel addSubview:grip];
    [self.localTimerPanel addSubview:[self makeBtn:CGRectMake(188, 4, 29, 25)
        title:@"×" bg:dark action:@selector(closeLocalTimerPanel:)]];

    NSArray<NSString *> *seekTitles = @[@"−30ث", @"+30ث", @"5د", @"10د"];
    NSInteger seekTags[] = {-30, 30, 300, 600};
    for (NSInteger i = 0; i < 4; ++i) {
        UIButton *b = [self makeBtn:CGRectMake(5 + 54*i, 35, 50, 27)
            title:seekTitles[i] bg:dark
            action:i < 2 ? @selector(adjustLocalTimer:) : @selector(presetLocalTimer:)];
        b.tag = seekTags[i];
        [self.localTimerPanel addSubview:b];
    }
    self.localTimerRunButton = [self makeBtn:CGRectMake(5, 68, 66, 27)
        title:@"▶ ابدأ" bg:accent action:@selector(toggleLocalTimerRunning:)];
    [self.localTimerPanel addSubview:self.localTimerRunButton];
    self.localTimerRateButton = [self makeBtn:CGRectMake(77, 68, 66, 27)
        title:@"الوقت ×1" bg:accent action:@selector(cycleLocalTimerRate:)];
    [self.localTimerPanel addSubview:self.localTimerRateButton];
    [self.localTimerPanel addSubview:[self makeBtn:CGRectMake(149, 68, 68, 27)
        title:@"إعادة 5د" bg:dark action:@selector(resetLocalTimer:)]];

    [self.containerView addSubview:self.localTimerPanel];
    self.containerView.localTimerPanel = self.localTimerPanel;
    [self refreshLocalTimerDisplay];
}

- (void)refreshLocalTimerDisplay {
    gOGSLocalTimer.advance(OGSLocalTimerNow());
    if (!self.localTimerValueButton) return;
    NSInteger seconds = (NSInteger)ceil(fmax(0.0, gOGSLocalTimer.remaining) - 0.000001);
    [self.localTimerValueButton setTitle:[NSString stringWithFormat:@"⏱ %02ld:%02ld",
        (long)(seconds / 60), (long)(seconds % 60)] forState:UIControlStateNormal];
    [self.localTimerRunButton setTitle:gOGSLocalTimer.running ? @"⏸ توقف" : @"▶ ابدأ"
        forState:UIControlStateNormal];
    [self.localTimerRateButton setTitle:[NSString stringWithFormat:@"الوقت ×%.2g", gOGSLocalTimer.rate]
        forState:UIControlStateNormal];
}

- (void)toggleLocalTimerPanel:(UIButton *)sender {
    (void)sender;
    self.localTimerPanel.hidden = !self.localTimerPanel.hidden;
    [self refreshLocalTimerDisplay];
}
- (void)closeLocalTimerPanel:(UIButton *)sender {
    (void)sender;
    self.localTimerPanel.hidden = YES;
}
- (void)noopLocalTimerGrip:(UIButton *)sender { (void)sender; }
- (void)adjustLocalTimer:(UIButton *)sender {
    gOGSLocalTimer.adjust((double)sender.tag, OGSLocalTimerNow());
    [self refreshLocalTimerDisplay];
}
- (void)presetLocalTimer:(UIButton *)sender {
    gOGSLocalTimer.setSeconds((double)sender.tag, OGSLocalTimerNow());
    [self refreshLocalTimerDisplay];
}
- (void)toggleLocalTimerRunning:(UIButton *)sender {
    (void)sender;
    gOGSLocalTimer.toggle(OGSLocalTimerNow());
    [self refreshLocalTimerDisplay];
}
- (void)cycleLocalTimerRate:(UIButton *)sender {
    (void)sender;
    const double rate = gOGSLocalTimer.rate;
    const double next = rate >= 3.99 ? 0.25 :
        rate >= 1.99 ? 4.0 : rate >= 0.99 ? 2.0 :
        rate >= 0.49 ? 1.0 : 0.5;
    gOGSLocalTimer.setRate(next, OGSLocalTimerNow());
    [self refreshLocalTimerDisplay];
}
- (void)resetLocalTimer:(UIButton *)sender {
    (void)sender;
    gOGSLocalTimer.reset(OGSLocalTimerNow());
    [self refreshLocalTimerDisplay];
}
- (void)moveLocalTimerPanel:(UIPanGestureRecognizer *)gesture {
    UIView *pad = self.localTimerPanel;
    UIView *parent = self.containerView;
    if (!pad || !parent) return;
    CGPoint delta = [gesture translationInView:parent];
    CGFloat maxX = MAX(0.0, CGRectGetWidth(parent.bounds) - CGRectGetWidth(pad.bounds) - 4.0);
    CGFloat maxY = MAX(0.0, CGRectGetHeight(parent.bounds) - CGRectGetHeight(pad.bounds) - 4.0);
    CGRect frame = pad.frame;
    frame.origin.x = MIN(maxX, MAX(0.0, frame.origin.x + delta.x));
    frame.origin.y = MIN(maxY, MAX(0.0, frame.origin.y + delta.y));
    pad.frame = frame;
    [gesture setTranslation:CGPointZero inView:parent];
    if (gesture.state == UIGestureRecognizerStateEnded) {
        NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
        [prefs setDouble:maxX > 0.0 ? frame.origin.x / maxX : 0.0 forKey:@"ogs55.timerX"];
        [prefs setDouble:maxY > 0.0 ? frame.origin.y / maxY : 0.0 forKey:@"ogs55.timerY"];
    }
}
- (void)promptLocalTimerValue:(UIButton *)sender {
    (void)sender;
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) return;
    NSInteger seconds = (NSInteger)ceil(fmax(0.0, gOGSLocalTimer.remaining));
    UIAlertController *dialog = [UIAlertController alertControllerWithTitle:@"ضبط المؤقت المحلي"
        message:@"اكتب دقائق:ثواني حتى 99:59 — لا يغيّر مؤقت الجولة الشبكي"
        preferredStyle:UIAlertControllerStyleAlert];
    [dialog addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        field.placeholder = @"05:00";
        field.text = [NSString stringWithFormat:@"%02ld:%02ld",
            (long)(seconds / 60), (long)(seconds % 60)];
    }];
    [dialog addAction:[UIAlertAction actionWithTitle:@"تطبيق"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            (void)a;
            NSString *raw = [dialog.textFields.firstObject.text
                stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            NSArray<NSString *> *parts = [raw componentsSeparatedByString:@":"];
            if (parts.count != 2 || parts[0].length == 0 || parts[1].length == 0) {
                [self showQuickNotice:@"اكتب الوقت بالشكل 05:00"]; return;
            }
            NSCharacterSet *invalid = NSCharacterSet.decimalDigitCharacterSet.invertedSet;
            if ([parts[0] rangeOfCharacterFromSet:invalid].location != NSNotFound ||
                [parts[1] rangeOfCharacterFromSet:invalid].location != NSNotFound) {
                [self showQuickNotice:@"الوقت يقبل أرقامًا فقط"]; return;
            }
            NSInteger m = parts[0].integerValue;
            NSInteger sec = parts[1].integerValue;
            if (m > 99 || sec > 59) {
                [self showQuickNotice:@"الحد الأقصى 99:59"]; return;
            }
            gOGSLocalTimer.setSeconds((double)(m * 60 + sec), OGSLocalTimerNow());
            [self refreshLocalTimerDisplay];
        }]];
    [dialog addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    [root presentViewController:dialog animated:YES completion:nil];
}
