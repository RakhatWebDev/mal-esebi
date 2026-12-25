package kz.malesebi.app;
import android.app.Activity;
import android.os.Bundle;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
public class MainActivity extends Activity {
  private WebView web;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    web = new WebView(this);
    WebSettings s = web.getSettings();
    s.setJavaScriptEnabled(true);
    s.setDomStorageEnabled(true);
    s.setDatabaseEnabled(true);
    s.setAllowFileAccess(true);
    s.setTextZoom(100);
    web.setWebViewClient(new WebViewClient());
    setContentView(web);
    if (b == null) web.loadUrl("file:///android_asset/index.html"); else web.restoreState(b);
  }
  @Override protected void onSaveInstanceState(Bundle out) { super.onSaveInstanceState(out); web.saveState(out); }
  @Override public void onBackPressed() {
    web.evaluateJavascript("(function(){if(location.hash&&location.hash!=='#today'){location.hash='#today';return 1}return 0})()", v -> { if (!"1".equals(v)) finish(); });
  }
}
