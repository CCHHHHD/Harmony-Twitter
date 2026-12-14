import { common } from '@kit.AbilityKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import promptAction from '@ohos.promptAction';
import {
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  ScrollEffectType
} from '@kit.UIDesignKit';
import { STORAGE_KEY_PAGE_TRANSITION_MODE, DEFAULT_PAGE_TRANSITION_MODE } from '../services/PageTransitionSettingsStore';
import { pageSystemTransition, PageTransitionMotion } from '../utils/PageTransition';
import { APP_FONT_FAMILY_KEY, DEFAULT_APP_FONT_FAMILY } from '../services/AppFontStore';
import { destinationTitleBarStyle } from '../utils/DestinationTitleBar';
import { cardSurfaceColor, pageSurfaceColor } from '../utils/ThemeColors';
import { writeComposerPhoto } from '../services/ComposerPhotoEditing';

const SPLIT_MIN: number = 2;
const SPLIT_MAX: number = 20;

export interface ImageSplitRouteParam {
  imageUri: string;
  maxCount: number;
}

export interface ImageSplitResult {
  imageUris: string[];
}

@Builder
export function ImageSplitBuilder(): void {
  ImageSplitPage();
}

@Component
struct ImageSplitPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(STORAGE_KEY_PAGE_TRANSITION_MODE) private pageTransitionMode: string = DEFAULT_PAGE_TRANSITION_MODE;
  @StorageProp(APP_FONT_FAMILY_KEY) private appFontFamily: string = DEFAULT_APP_FONT_FAMILY;
  @StorageProp('harmonyx.display_mode') private themeDisplayMode: string = '';
  @StorageProp('harmonyx.dark_surface') private themeDarkSurface: string = '';
  @StorageLink('harmonyx.accent_color') accentColor: string = '#007DFF';
  @StorageLink('harmonyx.title_bar_style_mode') titleBarStyleMode: number = 0;
  @StorageProp('harmonyx.navigation_indicator_height') bottomInset: number = 0;

  @State private pageMotion: PageTransitionMotion = new PageTransitionMotion();
  @State private loading: boolean = true;
  @State private processing: boolean = false;
  @State private sliceCount: number = 4;
  @State private imageRatio: number = 1;
  @State private hasError: boolean = false;

  private imageUri: string = '';
  private maxCount: number = SPLIT_MAX;
  private active: boolean = true;

  private context(): common.UIAbilityContext {
    return getContext(this) as common.UIAbilityContext;
  }

  private text(resource: Resource): string {
    return this.context().resourceManager.getStringSync(resource);
  }

  aboutToAppear(): void { this.active = true; }
  aboutToDisappear(): void { this.active = false; }

  private readRoute(param: ImageSplitRouteParam): void {
    this.imageUri = param?.imageUri ?? '';
    this.maxCount = Math.max(SPLIT_MIN, Math.min(SPLIT_MAX, param?.maxCount ?? SPLIT_MAX));
    this.sliceCount = Math.max(SPLIT_MIN, Math.min(4, this.maxCount));
    void this.loadImageInfo();
  }

  private async loadImageInfo(): Promise<void> {
    this.loading = true;
    this.hasError = false;
    let file: fileIo.File | undefined;
    let source: image.ImageSource | undefined;
    try {
      if (this.imageUri.length === 0) { throw new Error('missing_image'); }
      file = await fileIo.open(this.imageUri, fileIo.OpenMode.READ_ONLY);
      source = image.createImageSource(file.fd);
      const info: image.ImageInfo = await source.getImageInfo();
      const size: image.Size = info.size;
      if (size.width <= 0 || size.height <= 0) { throw new Error('invalid_image'); }
      this.imageRatio = size.width / size.height;
    } catch (error) {
      if (this.active) { this.hasError = true; }
    } finally {
      if (source !== undefined) { try { await source.release(); } catch (e) {} }
      if (file !== undefined) { try { fileIo.closeSync(file.fd); } catch (e) {} }
      if (this.active) { this.loading = false; }
    }
  }

  // Slice the ORIGINAL image into equal vertical strips, left to right.
  // Each strip is decoded directly from the source file with an exact pixel
  // region (ImageKit createPixelMap + desiredRegion). This avoids OffscreenCanvas
  // entirely: drawing a PixelMap into a tiny per-strip canvas then reading it
  // back produced blank/empty strips on a real device. Decoding the region from
  // the original file is deterministic — every strip gets exactly its own
  // pixels, in order, at full resolution.
  private async doSplit(): Promise<void> {
    if (this.processing || this.loading || this.imageUri.length === 0) { return; }
    this.processing = true;
    this.hasError = false;
    const saved: string[] = [];
    let file: fileIo.File | undefined;
    let source: image.ImageSource | undefined;
    try {
      file = await fileIo.open(this.imageUri, fileIo.OpenMode.READ_ONLY);
      source = image.createImageSource(file.fd);
      const size: image.Size = (await source.getImageInfo()).size;
      const count: number = Math.max(SPLIT_MIN, Math.min(this.sliceCount, this.maxCount, size.width));
      if (count < SPLIT_MIN) { throw new Error('image_too_small'); }
      for (let index: number = 0; index < count; index++) {
        const left: number = Math.floor(index * size.width / count);
        const right: number = Math.floor((index + 1) * size.width / count);
        const width: number = Math.max(1, right - left);
        const strip: image.PixelMap = await source.createPixelMap({
          desiredRegion: { x: left, y: 0, size: { width: width, height: size.height } },
          editable: false
        });
        try {
          if ((strip.getImageInfoSync().size.width) <= 0) { throw new Error('empty_strip'); }
          saved.push(await writeComposerPhoto(this.context(), strip));
        } finally {
          await strip.release();
        }
      }
      if (saved.length !== count) { throw new Error('slice_count_mismatch'); }
      const result: ImageSplitResult = { imageUris: saved };
      this.pageStack.pop(result);
    } catch (error) {
      saved.forEach((uri: string): void => {
        try { fileIo.unlinkSync(new fileUri.FileUri(uri).path); } catch (e) {}
      });
      if (this.active) {
        this.hasError = true;
        promptAction.showToast({ message: this.text($r('app.string.image_split_failed')), duration: 2000 });
      }
    } finally {
      if (source !== undefined) { try { await source.release(); } catch (e) {} }
      if (file !== undefined) { try { fileIo.closeSync(file.fd); } catch (e) {} }
      if (this.active) { this.processing = false; }
    }
  }

  private changeCount(delta: number): void {
    const next: number = Math.max(SPLIT_MIN, Math.min(this.maxCount, this.sliceCount + delta));
    this.sliceCount = next;
  }

  @Builder
  private SplitPreview(): void {
    Stack({ alignContent: Alignment.TopStart }) {
      Image(this.imageUri)
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Fill);
      Row() {
        ForEach(Array.from({ length: this.sliceCount }, (_: number, i: number): number => i),
          (index: number): void => {
            Column()
              .layoutWeight(1)
              .height('100%')
              .border({
                width: { right: index < this.sliceCount - 1 ? 2 : 0 },
                color: this.accentColor
              });
          }, (index: number): string => index.toString());
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None);
    }
    .width('100%')
    .aspectRatio(this.imageRatio)
    .borderRadius(14)
    .clip(true)
    .backgroundColor($r('app.color.bg_secondary_btn'));
  }

  @Builder
  private CountControl(): void {
    Row({ space: 16 }) {
      Button() {
        SymbolGlyph($r('sys.symbol.minus')).fontSize(18).fontColor([$r('app.color.text_primary')]);
      }
      .width(44)
      .height(44)
      .borderRadius(22)
      .backgroundColor($r('app.color.bg_secondary_btn'))
      .enabled(!this.processing && this.sliceCount > SPLIT_MIN)
      .onClick((): void => this.changeCount(-1));

      Column({ space: 2 }) {
        Text(this.sliceCount.toString())
          .fontFamily(this.appFontFamily)
          .fontSize(30)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'));
        Text($r('app.string.image_split_unit'))
          .fontFamily(this.appFontFamily)
          .fontSize($r('sys.float.Caption_M'))
          .fontColor($r('app.color.text_secondary'));
      }
      .width(72)
      .alignItems(HorizontalAlign.Center);

      Button() {
        SymbolGlyph($r('sys.symbol.plus')).fontSize(18).fontColor([$r('app.color.text_primary')]);
      }
      .width(44)
      .height(44)
      .borderRadius(22)
      .backgroundColor($r('app.color.bg_secondary_btn'))
      .enabled(!this.processing && this.sliceCount < this.maxCount)
      .onClick((): void => this.changeCount(1));

      Blank();

      Slider({ value: this.sliceCount, min: SPLIT_MIN, max: this.maxCount, step: 1 })
        .layoutWeight(1)
        .enabled(!this.processing)
        .onChange((value: number): void => { this.sliceCount = Math.round(value); });
    }
    .width('100%')
    .alignItems(VerticalAlign.Center);
  }

  build(): void {
    HdsNavDestination() {
      Column() {
        Scroll() {
          Column({ space: 16 }) {
            if (this.loading) {
              LoadingProgress().width(40).height(40).color(this.accentColor)
                .margin({ top: 80 });
            } else if (this.hasError) {
              Column({ space: 12 }) {
                Text($r('app.string.image_split_failed'))
                  .fontFamily(this.appFontFamily)
                  .fontSize($r('sys.float.Body_M'))
                  .fontColor($r('app.color.danger'));
                Button($r('app.string.image_split_retry'))
                  .onClick((): void => { void this.loadImageInfo(); });
              }.margin({ top: 80 });
            } else {
              this.SplitPreview();
              Text($r('app.string.image_split_hint'))
                .fontFamily(this.appFontFamily)
                .fontSize($r('sys.float.Body_M'))
                .fontColor($r('app.color.text_secondary'))
                .width('100%');
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 16, bottom: 16 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })

        Column({ space: 14 }) {
          Text($r('app.string.image_split_count'))
            .fontFamily(this.appFontFamily)
            .fontSize($r('sys.float.Title_S'))
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .width('100%');
          this.CountControl();
          Button($r('app.string.image_split_action'))
            .width('100%')
            .height(46)
            .fontSize($r('sys.float.Body_L'))
            .fontColor($r('app.color.text_on_brand'))
            .backgroundColor(this.accentColor)
            .enabled(!this.processing && !this.loading && !this.hasError)
            .onClick((): void => { void this.doSplit(); });
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 + this.bottomInset })
        .backgroundColor(cardSurfaceColor(this.themeDisplayMode, this.themeDarkSurface))
        .border({ width: 0.5, color: $r('app.color.divider') })
        .borderRadius(22);
      }
      .width('100%')
      .height('100%')
      .backgroundColor(pageSurfaceColor(this.themeDisplayMode, this.themeDarkSurface));
    }
    .scale({ x: this.pageMotion.scale, y: this.pageMotion.scale })
    .opacity(this.pageMotion.opacity)
    .systemTransition(pageSystemTransition(this.pageTransitionMode))
    .onReady((context: NavDestinationContext): void => {
      this.pageMotion.attach(context);
      const param: ImageSplitRouteParam = context.pathInfo?.param as ImageSplitRouteParam;
      if (param !== undefined && param !== null) {
        this.readRoute(param);
      }
    })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .hideBackButton(false)
    .titleBar({
      avoidLayoutSafeArea: true,
      content: { title: { mainTitle: $r('app.string.image_split_title') } },
      style: destinationTitleBarStyle(ScrollEffectType.GRADIENT_BLUR, this.themeDisplayMode,
        this.themeDarkSurface, this.titleBarStyleMode)
    })
    .onBackPressed((): boolean => {
      if (!this.processing) { this.pageStack.pop(); }
      return true;
    })
    .backgroundColor(pageSurfaceColor(this.themeDisplayMode, this.themeDarkSurface));
  }
}
