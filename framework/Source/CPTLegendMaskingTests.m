#import "CPTLegendMaskingTests.h"

#import "CPTAxisSet.h"
#import "CPTColor.h"
#import "CPTFill.h"
#import "CPTLegend.h"
#import "CPTPlotArea.h"
#import "CPTPlotAreaFrame.h"
#import "CPTScatterPlot.h"
#import "CPTUtilities.h"
#import "CPTXYGraph.h"

static const CGFloat CPTLegendMaskingGraphWidth  = 200.0;
static const CGFloat CPTLegendMaskingGraphHeight = 100.0;

@interface CPTLegendMaskingTests()

@property (nonatomic, readwrite, strong, nullable) CPTXYGraph *graph;
@property (nonatomic, readonly, nonnull) CPTLegend *legend;

-(BOOL)pixelIsFilledAtX:(CGFloat)x y:(CGFloat)y inContext:(nonnull CGContextRef)context;
-(nonnull CGContextRef)newContextOfSize:(CGSize)size CF_RETURNS_RETAINED;
-(nonnull CGContextRef)newRenderedGraph CF_RETURNS_RETAINED;
-(CGFloat)plotBottomInGraph;
-(CGFloat)plotBottomInLegend;
-(BOOL)legendShowsOnScreenAtY:(CGFloat)y;

@end

#pragma mark -

/// A legend of ten rows hangs from the top left of a plot that ends 30 points above the graph's bottom edge.
@implementation CPTLegendMaskingTests

@synthesize graph;
@dynamic legend;

-(void)setUp
{
    CPTXYGraph *newGraph = [[CPTXYGraph alloc] initWithFrame:CPTRectMake(0.0, 0.0, CPTLegendMaskingGraphWidth, CPTLegendMaskingGraphHeight)];

    newGraph.paddingLeft   = 0.0;
    newGraph.paddingRight  = 0.0;
    newGraph.paddingTop    = 0.0;
    newGraph.paddingBottom = 0.0;

    CPTPlotAreaFrame *frame = newGraph.plotAreaFrame;

    frame.paddingLeft      = 0.0;
    frame.paddingRight     = 0.0;
    frame.paddingTop       = 0.0;
    frame.paddingBottom    = 30.0;
    frame.borderLineStyle  = nil;
    newGraph.axisSet.hidden = YES;

    for ( NSUInteger index = 0; index < 10; index++ ) {
        CPTScatterPlot *plot = [[CPTScatterPlot alloc] init];
        plot.title = [NSString stringWithFormat:@"Plot %lu", (unsigned long)index];
        [newGraph addPlot:plot];
    }

    CPTLegend *newLegend = [CPTLegend legendWithGraph:newGraph];
    newLegend.fill            = [CPTFill fillWithColor:[CPTColor redColor]];
    newLegend.numberOfColumns = 1;
    newGraph.legend           = newLegend;
    newGraph.legendAnchor     = CPTRectAnchorTopLeft;

    self.graph = newGraph;
    [newGraph layoutIfNeeded];
    [newLegend layoutIfNeeded];
}

-(void)tearDown
{
    self.graph = nil;
}

-(nonnull CPTLegend *)legend
{
    CPTLegend *theLegend = self.graph.legend;

    XCTAssertNotNil(theLegend);
    return theLegend ?: [[CPTLegend alloc] init];
}

#pragma mark - Helpers

-(nonnull CGContextRef)newContextOfSize:(CGSize)size
{
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef context       = CGBitmapContextCreate(NULL, (size_t)size.width, (size_t)size.height, 8, 0, colorSpace, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);

    CGColorSpaceRelease(colorSpace);
    return context;
}

-(nonnull CGContextRef)newRenderedGraph
{
    CGContextRef context = [self newContextOfSize:CGSizeMake(CPTLegendMaskingGraphWidth, CPTLegendMaskingGraphHeight)];

    [self.graph layoutAndRenderInContext:context];
    return context;
}

/// Bitmap rows run from the top while the context's y runs from the bottom.
-(BOOL)pixelIsFilledAtX:(CGFloat)x y:(CGFloat)y inContext:(nonnull CGContextRef)context
{
    const uint8_t *data = CGBitmapContextGetData(context);
    size_t row          = CGBitmapContextGetHeight(context) - 1 - (size_t)y;
    size_t offset       = row * CGBitmapContextGetBytesPerRow(context) + (size_t)x * 4;

    return data[offset + 3] > 0;
}

-(CGFloat)plotBottomInGraph
{
    CPTPlotArea *plotArea = self.graph.plotAreaFrame.plotArea;

    return CGRectGetMinY([self.graph convertRect:plotArea.bounds fromLayer:plotArea]);
}

-(CGFloat)plotBottomInLegend
{
    CPTPlotArea *plotArea = self.graph.plotAreaFrame.plotArea;

    return CGRectGetMinY([self.legend convertRect:plotArea.bounds fromLayer:plotArea]);
}

-(BOOL)legendShowsOnScreenAtY:(CGFloat)y
{
    CPTLegend *theLegend = self.legend;
    CAShapeLayer *mask   = (CAShapeLayer *)theLegend.mask;

    if ( !mask ) {
        return CGRectContainsPoint(theLegend.bounds, CGPointMake(2.0, y));
    }
    XCTAssertTrue([mask isKindOfClass:[CAShapeLayer class]]);
    XCTAssertTrue(CGRectEqualToRect(mask.frame, theLegend.bounds));

    CGPathRef path = mask.path;

    return path && CGPathContainsPoint(path, NULL, CGPointMake(2.0, y), false);
}

#pragma mark - Tests

-(void)testTheLegendHangsBelowThePlotUnlessItIsMasked
{
    CGFloat plotBottom = [self plotBottomInGraph];

    XCTAssertLessThan(CGRectGetMinY(self.legend.frame), plotBottom, @"the legend is taller than the plot");

    CGContextRef context = [self newRenderedGraph];

    XCTAssertTrue([self pixelIsFilledAtX:2.0 y:plotBottom - 5.0 inContext:context]);
    CGContextRelease(context);
}

-(void)testAMaskedLegendDrawsNothingBelowThePlotWhenTheGraphIsRendered
{
    self.legend.masksToPlotArea = YES;
    CGFloat plotBottom = [self plotBottomInGraph];

    CGContextRef context = [self newRenderedGraph];

    XCTAssertTrue([self pixelIsFilledAtX:2.0 y:plotBottom + 5.0 inContext:context], @"the rows inside the plot still show");
    XCTAssertTrue([self pixelIsFilledAtX:2.0 y:CPTLegendMaskingGraphHeight - 2.0 inContext:context], @"the top row still shows");
    XCTAssertFalse([self pixelIsFilledAtX:2.0 y:plotBottom - 5.0 inContext:context]);
    XCTAssertFalse([self pixelIsFilledAtX:2.0 y:2.0 inContext:context]);
    CGContextRelease(context);
}

/// Core Animation composites the legend through its mask, which offscreen rendering ignores, so the mask's shape is what shows.
-(void)testAMaskedLegendShowsOnScreenOnlyOverThePlot
{
    CPTLegend *theLegend = self.legend;

    XCTAssertNil(theLegend.mask);
    theLegend.masksToPlotArea = YES;
    [self.graph layoutIfNeeded];
    [theLegend layoutIfNeeded];

    CGFloat plotBottom = [self plotBottomInLegend];

    XCTAssertGreaterThan(plotBottom, CGRectGetMinY(theLegend.bounds) + 5.0, @"the legend hangs below the plot");
    XCTAssertTrue([self legendShowsOnScreenAtY:plotBottom + 5.0]);
    XCTAssertTrue([self legendShowsOnScreenAtY:CGRectGetMaxY(theLegend.bounds) - 1.0]);
    XCTAssertFalse([self legendShowsOnScreenAtY:plotBottom - 5.0]);

    theLegend.masksToPlotArea = NO;
    XCTAssertNil(theLegend.mask, @"an unmasked legend shows whole");
}

-(void)testAMaskedLegendThatFitsTheGraphDrawsWhole
{
    self.legend.masksToPlotArea         = YES;
    self.graph.plotAreaFrame.paddingBottom = 0.0;
    self.graph.bounds                     = CPTRectMake(0.0, 0.0, CPTLegendMaskingGraphWidth, CPTLegendMaskingGraphHeight * 4.0);
    [self.graph layoutIfNeeded];

    CGRect legendFrame   = self.legend.frame;
    CGContextRef context = [self newContextOfSize:CGSizeMake(CPTLegendMaskingGraphWidth, CPTLegendMaskingGraphHeight * 4.0)];

    [self.graph layoutAndRenderInContext:context];
    XCTAssertTrue([self pixelIsFilledAtX:2.0 y:CGRectGetMinY(legendFrame) + 1.0 inContext:context], @"the bottom row shows");
    XCTAssertTrue([self pixelIsFilledAtX:CGRectGetMaxX(legendFrame) - 2.0 y:CGRectGetMaxY(legendFrame) - 2.0 inContext:context], @"the top right corner shows");
    CGContextRelease(context);
}

-(void)testAMaskedLegendOutsideAGraphShowsWhole
{
    CPTLegend *theLegend = [CPTLegend legendWithPlots:@[[[CPTScatterPlot alloc] init]]];

    theLegend.fill            = [CPTFill fillWithColor:[CPTColor redColor]];
    theLegend.masksToPlotArea = YES;
    [theLegend layoutIfNeeded];

    CGRect bounds        = theLegend.bounds;
    CGContextRef context = [self newContextOfSize:bounds.size];

    [theLegend layoutAndRenderInContext:context];
    XCTAssertTrue([self pixelIsFilledAtX:1.0 y:1.0 inContext:context]);
    XCTAssertTrue([self pixelIsFilledAtX:CGRectGetWidth(bounds) - 2.0 y:CGRectGetHeight(bounds) - 2.0 inContext:context]);
    XCTAssertNil(theLegend.mask);
    CGContextRelease(context);
}

-(void)testAMaskedLegendFollowsThePlotAsItShrinksAndGrows
{
    CPTLegend *theLegend = self.legend;

    theLegend.masksToPlotArea = YES;
    [self.graph layoutIfNeeded];
    [theLegend layoutIfNeeded];
    CGFloat tallPlotBottom = [self plotBottomInLegend];

    self.graph.plotAreaFrame.paddingBottom = 50.0;
    [self.graph layoutIfNeeded];
    [theLegend layoutIfNeeded];
    CGFloat shortPlotBottom = [self plotBottomInLegend];

    XCTAssertEqualWithAccuracy(shortPlotBottom - tallPlotBottom, 20.0, 0.5);
    XCTAssertFalse([self legendShowsOnScreenAtY:shortPlotBottom - 5.0]);

    CGContextRef context = [self newRenderedGraph];

    XCTAssertFalse([self pixelIsFilledAtX:2.0 y:[self plotBottomInGraph] - 5.0 inContext:context]);
    CGContextRelease(context);

    self.graph.plotAreaFrame.paddingBottom = 10.0;
    [self.graph layoutIfNeeded];
    [theLegend layoutIfNeeded];
    XCTAssertTrue([self legendShowsOnScreenAtY:tallPlotBottom - 5.0], @"rows come back as the plot grows");
}

-(void)testPresentationCopiesAndArchivesKeepTheMask
{
    CPTLegend *theLegend = [CPTLegend legendWithPlots:@[]];

    theLegend.masksToPlotArea = YES;

    CPTLegend *presented = [[CPTLegend alloc] initWithLayer:theLegend];
    CPTLegend *archived  = [self archiveRoundTrip:theLegend];

    XCTAssertTrue(presented.masksToPlotArea);
    XCTAssertTrue(archived.masksToPlotArea);
}

@end
