#import "CPTAxisSpacingTests.h"

#import "CPTAxisLabel.h"
#import "CPTMutablePlotRange.h"
#import "CPTPlotAreaFrame.h"
#import "CPTUtilities.h"
#import "CPTXYAxis.h"
#import "CPTXYAxisSet.h"
#import "CPTXYGraph.h"
#import "CPTXYPlotSpace.h"

@interface CPTAxisSpacingTests()

@property (nonatomic, readwrite, strong, nullable) CPTXYGraph *graph;
@property (nonatomic, readonly, nonnull) CPTXYAxis *yAxis;
@property (nonatomic, readonly, nonnull) CPTXYPlotSpace *plotSpace;

@end

#pragma mark -

@implementation CPTAxisSpacingTests

@synthesize graph;
@dynamic yAxis;
@dynamic plotSpace;

-(void)setUp
{
    CPTXYGraph *newGraph = [[CPTXYGraph alloc] initWithFrame:CPTRectMake(0.0, 0.0, 100.0, 300.0)];

    newGraph.paddingLeft   = 0.0;
    newGraph.paddingRight  = 0.0;
    newGraph.paddingTop    = 0.0;
    newGraph.paddingBottom = 0.0;

    CPTPlotAreaFrame *frame = newGraph.plotAreaFrame;
    frame.paddingLeft   = 0.0;
    frame.paddingRight  = 0.0;
    frame.paddingTop    = 0.0;
    frame.paddingBottom = 0.0;

    self.graph = newGraph;
    self.plotSpace.yRange = [CPTPlotRange plotRangeWithLocation:@0.0 length:@10.0];
}

-(void)tearDown
{
    self.graph = nil;
}

-(nonnull CPTXYAxis *)yAxis
{
    CPTXYAxis *axis = ((CPTXYAxisSet *)self.graph.axisSet).yAxis;

    XCTAssertNotNil(axis);
    return axis ?: [[CPTXYAxis alloc] init];
}

-(nonnull CPTXYPlotSpace *)plotSpace
{
    return (CPTXYPlotSpace *)self.graph.defaultPlotSpace;
}

#pragma mark -
#pragma mark Helpers

/// Resizes the graph and draws it, as a hosting view would; nothing tells the axis to relabel.
-(void)renderAtHeight:(CGFloat)height
{
    CGRect newFrame = CPTRectMake(0.0, 0.0, 100.0, height);

    self.graph.frame = newFrame;

    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef context       = CGBitmapContextCreate(NULL, 100, (size_t)height, 8, 0, colorSpace, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);

    [self.graph layoutAndRenderInContext:context];
    CGContextRelease(context);
    CGColorSpaceRelease(colorSpace);
}

-(nonnull CPTNumberArray *)sorted:(nullable NSSet<NSNumber *> *)values
{
    return [values.allObjects sortedArrayUsingSelector:@selector(compare:)] ?: @[];
}

-(nonnull CPTNumberArray *)majorTickValues
{
    return [self sorted:self.yAxis.majorTickLocations];
}

-(nonnull CPTNumberArray *)shownLabelValues
{
    NSMutableSet<NSNumber *> *values = [NSMutableSet set];

    for ( CPTAxisLabel *label in self.yAxis.axisLabels ) {
        if ( !label.contentLayer.hidden ) {
            [values addObject:label.tickLocation];
        }
    }
    return [self sorted:values];
}

-(nonnull CPTNumberArray *)numbers:(nonnull NSArray<NSString *> *)strings
{
    NSMutableArray<NSNumber *> *numbers = [NSMutableArray array];

    for ( NSString *string in strings ) {
        [numbers addObject:[NSDecimalNumber decimalNumberWithString:string]];
    }
    return numbers;
}

-(void)assertValues:(nonnull CPTNumberArray *)values equal:(nonnull NSArray<NSString *> *)expected message:(nonnull NSString *)message
{
    CPTNumberArray *expectedNumbers = [self numbers:expected];

    XCTAssertEqual(values.count, expectedNumbers.count, @"%@: %@", message, values);
    for ( NSUInteger i = 0; i < MIN(values.count, expectedNumbers.count); i++ ) {
        XCTAssertEqualWithAccuracy(values[i].doubleValue, expectedNumbers[i].doubleValue, 1.0e-9, @"%@: %@", message, values);
    }
}

-(nonnull NSArray<NSString *> *)stringsFrom:(double)first to:(double)last by:(double)step
{
    NSMutableArray<NSString *> *strings = [NSMutableArray array];

    double steps    = round((last - first) / step);
    NSInteger count = (NSInteger)steps;

    for ( NSInteger index = 0; index <= count; index++ ) {
        [strings addObject:[NSString stringWithFormat:@"%g", first + step * (double)index]];
    }
    return strings;
}

#pragma mark -
#pragma mark Unchanged without a spacing

-(void)testWithoutASpacingEqualDivisionsKeepThePreferredCount
{
    self.yAxis.labelingPolicy              = CPTAxisLabelingPolicyEqualDivisions;
    self.yAxis.preferredNumberOfMajorTicks = 3;

    [self renderAtHeight:300.0];
    [self assertValues:self.majorTickValues equal:@[@"0", @"5", @"10"] message:@"the preferred count"];

    [self renderAtHeight:60.0];
    [self assertValues:self.majorTickValues equal:@[@"0", @"5", @"10"] message:@"whatever the height"];
}

#pragma mark -
#pragma mark Equal divisions

-(void)testEqualDivisionsFollowTheHeightAndComeBackWhenItGrows
{
    self.yAxis.labelingPolicy          = CPTAxisLabelingPolicyEqualDivisions;
    self.yAxis.minimumMajorLabelSpacing = 30.0;

    [self renderAtHeight:300.0];
    XCTAssertEqual(self.majorTickValues.count, 11U, @"ten gaps of 30 pt fit in 300 pt: %@", self.majorTickValues);

    [self renderAtHeight:100.0];
    [self assertValues:self.majorTickValues equal:@[@"0", @"3.3333333333", @"6.6666666667", @"10"] message:@"three gaps fit in 100 pt"];

    [self renderAtHeight:20.0];
    [self assertValues:self.majorTickValues equal:@[@"0", @"10"] message:@"shorter than one gap, the ends remain"];

    [self renderAtHeight:300.0];
    XCTAssertEqual(self.majorTickValues.count, 11U, @"growing back brings the ticks back: %@", self.majorTickValues);
}

#pragma mark -
#pragma mark Automatic

-(void)testAutomaticTicksTakeTheSmallestRoundStepThatKeepsTheSpacing
{
    self.yAxis.labelingPolicy           = CPTAxisLabelingPolicyAutomatic;
    self.yAxis.minimumMajorLabelSpacing = 30.0;

    [self renderAtHeight:300.0];
    [self assertValues:self.majorTickValues equal:[self stringsFrom:0.0 to:10.0 by:1.0] message:@"a step of 1 is exactly 30 pt"];

    [self renderAtHeight:290.0];
    [self assertValues:self.majorTickValues equal:[self stringsFrom:0.0 to:10.0 by:2.0] message:@"just under, a step of 2"];

    [self renderAtHeight:140.0];
    [self assertValues:self.majorTickValues equal:@[@"0", @"5", @"10"] message:@"a step of 5 at 70 pt"];

    self.plotSpace.yRange = [CPTPlotRange plotRangeWithLocation:@(-0.2) length:@0.7];
    [self renderAtHeight:300.0];
    [self assertValues:self.majorTickValues equal:@[@"-0.2", @"-0.1", @"0", @"0.1", @"0.2", @"0.3", @"0.4", @"0.5"] message:@"decimal steps land exactly"];
}

-(void)testAutomaticTicksFallBackToTheEndsAndThenTheUpperEnd
{
    self.yAxis.labelingPolicy           = CPTAxisLabelingPolicyAutomatic;
    self.yAxis.minimumMajorLabelSpacing = 30.0;
    self.plotSpace.yRange               = [CPTPlotRange plotRangeWithLocation:@(-0.13) length:@0.59];

    [self renderAtHeight:50.0];
    [self assertValues:self.majorTickValues equal:@[@"-0.13", @"0.46"] message:@"room for one gap: both ends"];

    [self renderAtHeight:20.0];
    [self assertValues:self.majorTickValues equal:@[@"0.46"] message:@"not even that: the upper end"];
}

-(void)testAutomaticTicksOnAReversedRange
{
    self.yAxis.labelingPolicy           = CPTAxisLabelingPolicyAutomatic;
    self.yAxis.minimumMajorLabelSpacing = 30.0;
    self.plotSpace.yRange               = [CPTPlotRange plotRangeWithLocation:@10.0 length:@(-10.0)];

    [self renderAtHeight:140.0];
    [self assertValues:self.majorTickValues equal:@[@"0", @"5", @"10"] message:@"the same ticks upside down"];
}

-(void)testAZeroLengthRangeHasNoTicks
{
    self.yAxis.labelingPolicy           = CPTAxisLabelingPolicyAutomatic;
    self.yAxis.minimumMajorLabelSpacing = 30.0;
    self.plotSpace.yRange               = [CPTPlotRange plotRangeWithLocation:@5.0 length:@0.0];

    [self renderAtHeight:300.0];
    XCTAssertEqual(self.majorTickValues.count, 0U, @"%@", self.majorTickValues);
}

#pragma mark -
#pragma mark Provided locations and custom labels

-(void)testProvidedLabelsThinOutButTheirTicksStay
{
    self.plotSpace.yRange               = [CPTPlotRange plotRangeWithLocation:@0.0 length:@100.0];
    self.yAxis.labelingPolicy           = CPTAxisLabelingPolicyLocationsProvided;
    self.yAxis.majorTickLocations       = [NSSet setWithArray:@[@30, @50, @70]];
    self.yAxis.minimumMajorLabelSpacing = 30.0;

    [self renderAtHeight:300.0];
    [self assertValues:self.shownLabelValues equal:@[@"30", @"50", @"70"] message:@"60 pt apart, all three"];

    [self renderAtHeight:120.0];
    [self assertValues:self.shownLabelValues equal:@[@"30", @"70"] message:@"24 pt apart, every other one"];
    [self assertValues:self.majorTickValues equal:@[@"30", @"50", @"70"] message:@"the ticks stay"];

    [self renderAtHeight:60.0];
    [self assertValues:self.shownLabelValues equal:@[@"50"] message:@"too close even so, the middle one"];

    [self renderAtHeight:300.0];
    [self assertValues:self.shownLabelValues equal:@[@"30", @"50", @"70"] message:@"growing back brings them back"];
}

-(void)testCustomLabelsThinOutAndThoseOutOfRangeStayHidden
{
    self.plotSpace.yRange               = [CPTPlotRange plotRangeWithLocation:@0.0 length:@100.0];
    self.yAxis.labelingPolicy           = CPTAxisLabelingPolicyNone;
    self.yAxis.minimumMajorLabelSpacing = 30.0;

    NSMutableSet<CPTAxisLabel *> *labels = [NSMutableSet set];
    for ( NSNumber *value in @[@30, @50, @70, @150] ) {
        CPTAxisLabel *label = [[CPTAxisLabel alloc] initWithText:value.stringValue textStyle:self.yAxis.labelTextStyle];
        label.tickLocation = value;
        [labels addObject:label];
    }
    self.yAxis.axisLabels = labels;

    [self renderAtHeight:300.0];
    [self assertValues:self.shownLabelValues equal:@[@"30", @"50", @"70"] message:@"the one beyond the range stays hidden"];

    [self renderAtHeight:120.0];
    [self assertValues:self.shownLabelValues equal:@[@"30", @"70"] message:@"every other one"];

    [self renderAtHeight:60.0];
    [self assertValues:self.shownLabelValues equal:@[@"50"] message:@"the middle one"];
}

#pragma mark -
#pragma mark Minor ticks

-(void)testMinorTicksThinOutToTheMiddleOne
{
    self.plotSpace.yRange              = [CPTPlotRange plotRangeWithLocation:@0.0 length:@100.0];
    self.yAxis.labelingPolicy          = CPTAxisLabelingPolicyNone;
    self.yAxis.minorTickLocations      = [NSSet setWithArray:@[@10, @20, @40, @50, @60, @80, @90]];
    self.yAxis.minimumMinorTickSpacing = 8.0;

    [self renderAtHeight:300.0];
    [self assertValues:[self sorted:self.yAxis.displayedMinorTickLocations] equal:@[@"10", @"20", @"40", @"50", @"60", @"80", @"90"] message:@"30 pt apart, all"];

    [self renderAtHeight:60.0];
    [self assertValues:[self sorted:self.yAxis.displayedMinorTickLocations] equal:@[@"10", @"40", @"60", @"90"] message:@"every other one"];

    [self renderAtHeight:10.0];
    [self assertValues:[self sorted:self.yAxis.displayedMinorTickLocations] equal:@[@"50"] message:@"the middle one"];
    XCTAssertEqual(self.yAxis.minorTickLocations.count, 7U, @"the locations themselves stay");
}

#pragma mark -
#pragma mark Rounded ranges

-(void)testARangeWidensToRoundStepsThatKeepTheSpacing
{
    self.yAxis.minimumMajorLabelSpacing = 30.0;
    [self renderAtHeight:300.0];

    CPTPlotRange *data    = [CPTPlotRange plotRangeWithLocation:@(-0.123) length:@0.579];
    CPTPlotRange *rounded = [self.yAxis rangeRoundedToMajorTicksContainingRange:data];

    XCTAssertEqualObjects([NSDecimalNumber decimalNumberWithDecimal:rounded.locationDecimal], [NSDecimalNumber decimalNumberWithString:@"-0.2"]);
    XCTAssertEqualObjects([NSDecimalNumber decimalNumberWithDecimal:rounded.endDecimal], [NSDecimalNumber decimalNumberWithString:@"0.5"]);

    self.plotSpace.yRange     = rounded;
    self.yAxis.labelingPolicy = CPTAxisLabelingPolicyAutomatic;
    [self renderAtHeight:300.0];
    [self assertValues:self.majorTickValues equal:@[@"-0.2", @"-0.1", @"0", @"0.1", @"0.2", @"0.3", @"0.4", @"0.5"] message:@"the ticks land on both ends"];
}

-(void)testAShortAxisRoundsItsEndsToTwoSignificantDigits
{
    self.yAxis.minimumMajorLabelSpacing = 30.0;
    [self renderAtHeight:50.0];

    CPTPlotRange *rounded = [self.yAxis rangeRoundedToMajorTicksContainingRange:[CPTPlotRange plotRangeWithLocation:@(-0.123) length:@0.579]];

    XCTAssertEqualObjects([NSDecimalNumber decimalNumberWithDecimal:rounded.locationDecimal], [NSDecimalNumber decimalNumberWithString:@"-0.13"], @"a negative low rounds down");
    XCTAssertEqualObjects([NSDecimalNumber decimalNumberWithDecimal:rounded.endDecimal], [NSDecimalNumber decimalNumberWithString:@"0.46"]);
}

-(void)testAnEmptyRangeWidensAroundItself
{
    self.yAxis.minimumMajorLabelSpacing = 30.0;
    [self renderAtHeight:300.0];

    CPTPlotRange *rounded = [self.yAxis rangeRoundedToMajorTicksContainingRange:[CPTPlotRange plotRangeWithLocation:@0.0 length:@0.0]];

    XCTAssertEqualWithAccuracy(rounded.locationDouble, -1.0, 1.0e-9);
    XCTAssertEqualWithAccuracy(rounded.endDouble, 1.0, 1.0e-9);
}

#pragma mark -
#pragma mark Archiving

-(void)testTheSpacingsSurviveArchiving
{
    self.yAxis.minimumMajorLabelSpacing = 30.0;
    self.yAxis.minimumMinorTickSpacing  = 8.0;
    self.yAxis.labelFormatter           = nil;
    self.yAxis.minorTickLabelFormatter  = nil;

    CPTXYAxis *copy = [self archiveRoundTrip:self.yAxis];

    XCTAssertEqualWithAccuracy(copy.minimumMajorLabelSpacing, CPTFloat(30.0), CPTFloat(1.0e-9));
    XCTAssertEqualWithAccuracy(copy.minimumMinorTickSpacing, CPTFloat(8.0), CPTFloat(1.0e-9));
}

@end
