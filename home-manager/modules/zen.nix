{
  inputs,
  pkgs,
  lib,
  ...
}:
let
  extension = shortId: guid: {
    name = guid;
    value = {
      install_url = "https://addons.mozilla.org/en-US/firefox/downloads/latest/${shortId}/latest.xpi";
      installation_mode = "normal_installed";
    };
  };

  prefs = {
    # Check these out at about:config
    "extensions.pocket.enabled" = false;
    "extensions.autoDisableScopes" = 0;
    "browser.startup.homepage" = "https://strawmelonjuice.com/startpage/";
    "zen.welcome-screen.seen" = true;
    "zen.view.use-single-toolbar" = true;
    "general.useragent.locale" = "en-GB";
    # Tried setting this to false to get my own startpage but alas.
    "zen.urlbar.replace-newtab" = true;
    "browser.newtabpage.pinned" =
      ''[{"title":"My home","url":"https://strawmelonjuice.com/startpage/"}]'';
    "browser.policies.runOncePerModification.removeSearchEngines" =
      ''["Google","Bing","Amazon.com","eBay","Twitter","Perplexity"]'';
  };

  extensions = [
    # To add additional extensions, find it on addons.mozilla.org, find
    # the short ID in the url (like https://addons.mozilla.org/en-US/firefox/addon/!SHORT_ID!/)
    # Then go to https://addons.mozilla.org/api/v5/addons/addon/!SHORT_ID!/ to get the guid
    (extension "ublock-origin" "uBlock0@raymondhill.net")
    (extension "heylogin" "firefox@heylogin.com")
    (extension "margin" "hello@margin.at")
    (extension "netflix-party-is-now-teleparty" "firefox@teleparty.com")
    (extension "excalisave" "excalisave@atharvakadlag.github.io")
    (extension "cat-gatekeeper" "neko-extension@example.com")
    (extension "pronoundb" "firefox-addon@pronoundb.org")
    # ...
  ];

  # Bookmarks in a folder on the toolbar, in this order.
  bookmarkFolder =
    folder:
    map (bookmark: {
      Title = bookmark.title;
      URL = bookmark.url;
      Placement = "toolbar";
      Folder = folder;
    });

  quickstart = bookmarkFolder "start" [

    {
      title = "self";
      url = "https://strawmelonjuice.nl/";
    }
    {
      title = "forgejo";
      url = "https://forge.strawmelonjuice.nl/";
    }

    {
      title = "github";
      url = "https://github.com/";
    }
    {
      title = "tangle";
      url = "https://tangled.org/";
    }
  ];
  fontysBookmarks = bookmarkFolder "fontys" [
    {
      title = "canvas";
      url = "https://fontysict.instructure.com/";
    }
    {
      title = "mail";
      url = "https://outlook.cloud.microsoft/mail/";
    }
    {
      title = "duo";
      url = "https://mijn.duo.nl/";
    }
  ];

  puppyBookmarks = bookmarkFolder "puppy" [
    {
      title = "puppyvcs";
      url = "https://vcs.peoni.es/";
    }
    {
      title = "puppyhealth";
      url = "https://health.peoni.es/";
    }
    {
      title = "puppyfinance";
      url = "https://finance.peoni.es/";
    }
    {
      title = "PuppyID";
      url = "https://id.peoni.es/";
    }
    {
      title = "outline (notes)";
      url = "https://docs.peoni.es/";
    }
    {
      title = "grafana";
      url = "https://grafana.peoni.es/";
    }
    {
      title = "ada";
      url = "https://ada.peoni.es/";
    }
    {
      title = "puppy pds";
      url = "https://pds.peoni.es/";
    }
    {
      title = "ada's workbench";
      url = "https://ada-workbench.peoni.es/";
    }
  ];

in
{
  home.packages = [
    (pkgs.wrapFirefox
      inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.zen-browser-unwrapped
      {
        extraPrefs = lib.concatLines (
          lib.mapAttrsToList (
            name: value: "lockPref(${lib.strings.toJSON name}, ${lib.strings.toJSON value});"
          ) prefs
        );

        extraPolicies = {
          DisableTelemetry = true;
          ExtensionSettings = builtins.listToAttrs extensions;
          Bookmarks = quickstart ++ puppyBookmarks ++ fontysBookmarks;

          SearchEngines = {
            Default = "ddgnoai";
            Add = [
              {
                Name = "DuckDuckGo (no AI)";
                URLTemplate = "https://noai.duckduckgo.com/search?q={searchTerms}";
                IconURL = "https://duckduckgo.com/favicon.ico";
                Alias = "ddgnoai";
              }
              {
                Name = "nixpkgs packages";
                URLTemplate = "https://search.nixos.org/packages?query={searchTerms}";
                IconURL = "https://wiki.nixos.org/favicon.ico";
                Alias = "nixpkgs";
              }
              {
                Name = "Searchix";
                URLTemplate = "https://search.nix.ee/?OptionSet=programs&query={searchTerms}";
                IconURL = "https://search.nix.ee/favicon.ico";
                Alias = "nx";
              }
              {
                Name = "noogle";
                URLTemplate = "https://noogle.dev/q?term={searchTerms}";
                IconURL = "https://noogle.dev/favicon.ico";
                Alias = "ng";
              }
            ];
          };
        };
      }
    )
  ];
}
