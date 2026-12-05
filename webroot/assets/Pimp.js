/* NetFusion - "Network" page. Backend: pimp/pimp.sh (ported from PingPimp, MIT (c) 2026 STAN). */
const PimpSh = '/data/adb/modules/NetFusion/pimp/pimp.sh';
const PimpDnsProviders = [["cloudflare-standard","one.one.one.one"],["cloudflare-family","family.cloudflare-dns.com"],["cloudflare-security","security.cloudflare-dns.com"],["google","dns.google"],["quad9-standard","dns.quad9.net"],["quad9-unsecured","dns10.quad9.net"],["quad9-ecs","dns11.quad9.net"],["cleanbrowsing","doh.cleanbrowsing.org"],["cleanbrowsing-family","family-filter-dns.cleanbrowsing.org"],["cleanbrowsing-adult","adult-filter-dns.cleanbrowsing.org"],["cleanbrowsing-security","security-filter-dns.cleanbrowsing.org"],["nextdns","dns.nextdns.io"],["nextdns-anycast","anycast.dns.nextdns.io"],["adguard","dns.adguard-dns.com"],["adguard-family","family.adguard-dns.com"],["adguard-unfiltered","unfiltered.adguard-dns.com"],["opendns","dns.opendns.com"],["redfish","dns.rubyfish.cn"],["switch","dns.switch.ch"],["future","dns.futuredns.me"],["comss-west","dns.comss.one"],["comss-east","dns.east.comss.one"],["cira-private","family.canadianshield.cira.ca"],["cira-protected","protected.canadianshield.cira.ca"],["blah-finland","dot-fi.blahdns.com"],["blah-japan","dot-jp.blahdns.com"],["blah-germany","dot-de.blahdns.com"],["snopyta","fi.dot.dns.snopyta.org"],["dnsforfamily","dns-dot.dnsforfamily.com"],["cznic","odvr.nic.cz"],["ali","dns.alidns.com"],["cfiec","dns.cfiec.net"],["360","dot.360.cn"],["iij","public.dns.iij.jp"],["dnspod","dot.pub"],["privacy-singapore","dot.tiarap.org"],["privacy-japan","jp.tiar.app"],["oszx","dns.oszx.co"],["pumplex","dns.pumplex.com"],["applied-privacy","dot1.applied-privacy.net"],["decloudus","dns.decloudus.com"],["lelux","resolver-eu.lelux.fi"],["dnsforge","dnsforge.de"],["restena","kaitain.restena.lu"],["ffmuc","dot.ffmuc.net"],["digitale-gesellschaft","dns.digitale-gesellschaft.ch"],["libredns","dot.libredns.gr"],["ibksturm","ibksturm.synology.me"],["getdnsapi","getdnsapi.net"],["sinodun","dnsovertls.sinodun.com"],["sinodun1","dnsovertls1.sinodun.com"],["censurfridns-unicast","unicast.censurfridns.dk"],["censurfridns-anycast","anycast.censurfridns.dk"],["cmrg","dns.cmrg.net"],["larsdebruin","dns.larsdebruin.net"],["bitwiseshift","dns-tls.bitwiseshift.net"],["dnsprivacy1","ns1.dnsprivacy.at"],["dnsprivacy2","ns2.dnsprivacy.at"],["bitgeek","dns.bitgeek.in"],["neutopia","dns.neutopia.org"],["go6lab","privacydns.go6lab.si"],["securedns","dot.securedns.eu"],["niccl","dnsotls.lab.nic.cl"],["oarc","tls-dns-u.odvr.dns-oarc.net"],["aha-netherlands","dot.nl.ahadns.net"],["aha-india","dot.in.ahadns.net"],["aha-losangeles","dot.la.ahadns.net"],["aha-newyork","dot.ny.ahadns.net"],["aha-poland","dot.pl.ahadns.net"],["aha-italy","dot.it.ahadns.net"],["aha-spain","dot.es.ahadns.net"],["aha-norway","dot.no.ahadns.net"],["aha-chicago","dot.chi.ahadns.net"],["seby","dot.seby.io"],["dnslify","doh.dnslify.com"],["rethink-nonfiltering","max.rethinkdns.com"],["controld-nonfiltering","p0.freedns.controld.com"],["controld-malware","p1.freedns.controld.com"],["controld-ads","p2.freedns.controld.com"],["controld-social","p3.freedns.controld.com"],["mullvad-nonfiltering","doh.mullvad.net"],["mullvad-adblock","adblock.doh.mullvad.net"],["arapurayil","dns.arapurayil.com"],["openbld","ric.openbld.net"],["dandelionsprout","dandelionsprout.asuscomm.com"]];

const PimpPresets = [
    ['default', 'Default', 'Put back the values your device shipped with.'],
    ['game', 'Game', 'Small buffers and queues for the lowest latency.'],
    ['download', 'Download', 'Large buffers and queues for maximum throughput.'],
    ['streaming', 'Streaming', 'Medium buffers, smooth for video.'],
    ['social', 'Social', 'Snappy small bursts for chat and feeds.'],
    ['browsing', 'Browsing', 'Uses the same values as Social.'],
    ['outdoor', 'Outdoor', 'Tolerates weak signal and packet reordering.'],
];

const PimpToggleGroups = [
    ['Latency', [
        ['wifips', 'Wi-Fi Low Jitter', 'Turn off Wi-Fi power save on client interfaces. Hotspot interfaces are never touched.'],
        ['tc', 'Traffic Control', 'CAKE (or fq_codel) on the interface that carries your traffic. Overrides the QDISC tweak, use one or the other.'],
        ['nic', 'Disable NIC Offloading', 'Turn off GRO/GSO so packets are handled one by one. Needs ethtool.'],
        ['rps', 'RPS/XPS Steering', 'Spread packet processing over every CPU core.'],
        ['ksoft', 'ksoftirqd Priority', 'Raise the priority of the kernel thread that handles network interrupts.'],
        ['irq', 'IRQ Affinity', 'Pin network interrupts to the big cores. Skipped when the vendor irqbalance owns this.'],
        ['radio', 'Radio Daemon Priority', 'Raise the priority of rild and netd.'],
    ]],
    ['System', [
        ['conntrack', 'ConnTrack Table', 'Double the connection tracking table. Timeouts stay at kernel defaults.'],
        ['ipv6', 'Disable IPv6', 'IPv4 only. Switching live can briefly cycle airplane mode and drop calls. Refused on IPv6-only carriers.'],
        ['netstate', 'Quiet Network State', 'Stop always-on Wi-Fi scanning, Wi-Fi verbose logging and network stats.'],
        ['saver', 'Data Saver', 'Restrict background data and cap download at about 8 Mbit/s (Android 13+). Turn off when you need full speed.'],
    ]],
];

const PimpQ = S => `'${String(S).replace(/'/g, `'\\''`)}'`;
const PimpExec = (...A) => exec(`sh ${PimpSh} ${A.map(PimpQ).join(' ')}`);
let PimpQueue = Promise.resolve();
function PimpRun(...A) {
    const P = PimpQueue.then(() => PimpExec(...A));
    PimpQueue = P.catch(() => { });
    return P;
}

let PimpState = {}, PimpApps = [], PimpLabels = {}, PimpShown = 40, PimpFilter = 'all', PimpSearch = '';
const PimpEl = {};
const PimpHostOK = H => H.length > 0 && H.length <= 253 && /^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)*$/.test(H);
const PimpPretty = K => K.split('-').map(W => W.charAt(0).toUpperCase() + W.slice(1)).join(' ');

function PimpMake(Tag, Cls, Text) {
    const E = document.createElement(Tag);
    if (Cls) E.className = Cls;
    if (Text != null) E.textContent = Text;
    return E;
}

function PimpCard(Icon, Name, Desc, Opts = {}) {
    const Card = PimpMake('div', 'Card');
    const Row = PimpMake('div', 'Tweak');
    const Svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    Svg.setAttribute('class', 'TweakIcon');
    Svg.setAttribute('viewBox', '0 0 24 24');
    Svg.setAttribute('aria-hidden', 'true');
    const Use = document.createElementNS('http://www.w3.org/2000/svg', 'use');
    Use.setAttribute('href', '#' + Icon);
    Svg.appendChild(Use);
    const Body = PimpMake('div', 'TweakBody');
    Body.appendChild(PimpMake('div', 'TweakName', Name));
    if (Desc) Body.appendChild(PimpMake('div', 'TweakDescription', Desc));
    Row.append(Svg, Body);
    if (Opts.Switch) Row.appendChild(Opts.Switch);
    Card.appendChild(Row);
    return { Card, Row, Body };
}

function PimpSwitch(OnChange) {
    const Label = PimpMake('label', 'Switch');
    const Input = document.createElement('input');
    Input.type = 'checkbox';
    const Track = PimpMake('div', 'SwitchTrack');
    Track.appendChild(PimpMake('div', 'SwitchThumb'));
    Label.append(Input, Track);
    Input.addEventListener('change', () => OnChange(Input));
    return { Label, Input };
}

function PimpChip(Text, OnClick) {
    const B = PimpMake('button', 'TweakChip', Text);
    B.type = 'button';
    B.addEventListener('click', OnClick);
    return B;
}

function PimpFail(Tag, Err) {
    const Msg = String(Err || '').split('\n')[0] || 'failed';
    Log(`Pimp:${Tag}`, Msg);
    Toast(Msg.length > 70 ? Msg.slice(0, 67) + '…' : Msg);
}

/* ---------- presets + TCP ---------- */
function PimpBuildPresets(Container) {
    Container.appendChild(PimpMake('div', 'TweakCategory', 'Network Preset'));
    const C = PimpCard('PimpTune', 'Preset', PimpPresets[0][2]);
    const Chips = PimpMake('div', 'TweakChips');
    PimpEl.PresetDesc = C.Body.querySelector('.TweakDescription');
    PimpEl.PresetChips = new Map();
    for (const [Id, Label] of PimpPresets) {
        const Chip = PimpChip(Label, async () => {
            if (Chip.classList.contains('TweakChipActive')) return;
            Chips.classList.add('PimpBusy');
            try {
                const Out = await PimpRun('preset', Id);
                PimpState.preset = Id;
                Toast(`Preset > ${Label}`);
                Log('Pimp', `preset ${Id} | ${Out}`, 'Info');
            } catch (Err) { PimpFail('preset', Err); }
            Chips.classList.remove('PimpBusy');
            PimpPaint();
        });
        PimpEl.PresetChips.set(Id, Chip);
        Chips.appendChild(Chip);
    }
    C.Row.appendChild(Chips);
    C.Row.appendChild(PimpMake('div', 'TweakWarn', 'Overrides the NetDev and TCP Slow Start tweaks on the Tweaks page while active. The last one you apply wins.'));
    Container.appendChild(C.Card);
}

function PimpBuildTcp(Container) {
    const C = PimpCard('PimpTune', 'TCP Congestion Control', 'Algorithm used for new connections. Your kernel decides what is offered.');
    PimpEl.TcpChips = PimpMake('div', 'TweakChips');
    C.Row.appendChild(PimpEl.TcpChips);
    Container.appendChild(C.Card);
}

function PimpPaintTcp() {
    const Box = PimpEl.TcpChips;
    if (!Box) return;
    const List = (PimpState.tcp_list || '').split(/\s+/).filter(Boolean);
    Box.replaceChildren();
    if (!List.length) { Box.appendChild(PimpMake('div', 'TweakDescription', 'Not readable on this kernel.')); return; }
    const Cur = PimpState.tcp_cur;
    const Mk = (Value, Label, Active) => {
        const Chip = PimpChip(Label, async () => {
            if (Chip.classList.contains('TweakChipActive')) return;
            Box.classList.add('PimpBusy');
            try {
                const Out = await PimpRun('tcp', Value);
                PimpState.tcp = Value === 'default' ? '' : Value;
                PimpState.tcp_cur = String(Out).split(' ')[0] || Value;
                Toast(`TCP > ${Label}`);
            } catch (Err) { PimpFail('tcp', Err); }
            Box.classList.remove('PimpBusy');
            PimpRefresh();
        });
        Chip.classList.toggle('TweakChipActive', Active);
        return Chip;
    };
    Box.appendChild(Mk('default', 'Default', !PimpState.tcp));
    for (const A of List) Box.appendChild(Mk(A, A, PimpState.tcp === A));
    if (Cur) Box.title = `Now: ${Cur}`;
}

/* ---------- toggles ---------- */
function PimpBuildToggles(Container) {
    PimpEl.Toggles = new Map();
    for (const [Group, Items] of PimpToggleGroups) {
        Container.appendChild(PimpMake('div', 'TweakCategory', Group));
        for (const [Id, Name, Desc] of Items) {
            const Sw = PimpSwitch(async Input => {
                const On = Input.checked;
                Input.disabled = true;
                try {
                    const Out = await PimpRun('toggle', Id, On ? 'on' : 'off');
                    PimpState[`t.${Id}`] = On ? 'on' : 'off';
                    Toast(`${Name} > ${On ? 'On' : 'Off'}`);
                    Log('Pimp', `${Id} ${On ? 'on' : 'off'} | ${Out}`, 'Info');
                } catch (Err) {
                    Input.checked = !On;
                    PimpFail(Id, Err);
                }
                Input.disabled = false;
            });
            const C = PimpCard('PimpTune', Name, Desc, { Switch: Sw.Label });
            PimpEl.Toggles.set(Id, Sw.Input);
            Container.appendChild(C.Card);
        }
    }
}

/* ---------- DNS ---------- */
function PimpDnsSelect(Value, OnPick) {
    const Wrap = PimpMake('div', 'PimpField');
    const Sel = PimpMake('select', 'PimpSelect');
    Sel.appendChild(new Option('System default', 'default'));
    for (const [K, H] of PimpDnsProviders) Sel.appendChild(new Option(`${PimpPretty(K)} (${H})`, H));
    Sel.appendChild(new Option('Custom host…', '__custom'));
    const Input = PimpMake('input', 'PimpInput');
    Input.type = 'text';
    Input.placeholder = 'dns.example.com';
    Input.autocapitalize = 'off';
    Input.autocomplete = 'off';
    Input.spellcheck = false;
    Input.hidden = true;
    const Apply = PimpChip('Apply', () => {
        const H = Input.value.trim();
        if (!PimpHostOK(H)) { Toast('Not a valid hostname'); return; }
        OnPick(H);
    });
    Apply.hidden = true;
    const Assign = V => {
        const Known = V === 'default' || !V || PimpDnsProviders.some(([, H]) => H === V);
        Sel.value = !V ? 'default' : (Known ? V : '__custom');
        Input.hidden = Apply.hidden = Sel.value !== '__custom';
        if (!Known) Input.value = V;
    };
    Sel.addEventListener('change', () => {
        const Custom = Sel.value === '__custom';
        Input.hidden = Apply.hidden = !Custom;
        if (Custom) Input.focus(); else OnPick(Sel.value);
    });
    Wrap.append(Sel, Input, Apply);
    return { Wrap, Set: Assign };
}

function PimpBuildDns(Container) {
    Container.appendChild(PimpMake('div', 'TweakCategory', 'Private DNS'));
    const Run = async (Kind, Value) => {
        try {
            if (Kind === 'dns') await PimpRun('dns', Value);
            else await PimpRun('dns_net', Kind, Value);
            PimpState[Kind === 'dns' ? 'dns' : `dns_${Kind}`] = Value;
            Toast(`DNS > ${Value === 'default' ? 'System default' : Value}`);
        } catch (Err) { PimpFail('dns', Err); }
        PimpPaint();
    };
    const Main = PimpCard('PimpDns', 'DNS Provider', 'DNS-over-TLS for every network. Hotspot sharing temporarily falls back to the system default.');
    PimpEl.DnsMain = PimpDnsSelect('default', V => Run('dns', V));
    Main.Row.appendChild(PimpEl.DnsMain.Wrap);
    PimpEl.DnsMainCard = Main.Card;
    Container.appendChild(Main.Card);

    const Sw = PimpSwitch(async Input => {
        const On = Input.checked;
        Input.disabled = true;
        try {
            await PimpRun('dns_auto', On ? 'on' : 'off');
            PimpState.dns_auto = On ? 'on' : 'off';
            Toast(`Per-network DNS > ${On ? 'On' : 'Off'}`);
        } catch (Err) { Input.checked = !On; PimpFail('dns', Err); }
        Input.disabled = false;
        PimpPaint();
    });
    const Auto = PimpCard('PimpDns', 'Per-network DNS', 'Pick a different provider for Wi-Fi and mobile data. Follows the default route every few seconds.', { Switch: Sw.Label });
    PimpEl.DnsAutoSwitch = Sw.Input;
    const Fields = PimpMake('div', 'PimpFields');
    Fields.appendChild(PimpMake('div', 'PimpFieldLabel', 'Wi-Fi'));
    PimpEl.DnsWifi = PimpDnsSelect('default', V => Run('wifi', V));
    Fields.appendChild(PimpEl.DnsWifi.Wrap);
    Fields.appendChild(PimpMake('div', 'PimpFieldLabel', 'Mobile data'));
    PimpEl.DnsMobile = PimpDnsSelect('default', V => Run('mobile', V));
    Fields.appendChild(PimpEl.DnsMobile.Wrap);
    Auto.Row.appendChild(Fields);
    PimpEl.DnsFields = Fields;
    Container.appendChild(Auto.Card);
}

/* ---------- per-app rules ---------- */
function PimpBuildApps(Container) {
    Container.appendChild(PimpMake('div', 'TweakCategory', 'App Rules'));
    const C = PimpCard('PimpApps', 'Block and Boost', 'Block cuts an app off the network. Boost marks its traffic as high priority (needs router support to matter).');
    const Search = PimpMake('input', 'PimpInput PimpSearch');
    Search.type = 'search';
    Search.placeholder = 'Search apps';
    Search.autocomplete = 'off';
    Search.addEventListener('input', () => { PimpSearch = Search.value.trim().toLowerCase(); PimpShown = 40; PimpPaintApps(); });
    const Chips = PimpMake('div', 'TweakChips');
    PimpEl.AppFilters = new Map();
    for (const [Id, Label] of [['all', 'All'], ['iso', 'Blocked'], ['boost', 'Boosted']]) {
        const Chip = PimpChip(Label, () => { PimpFilter = Id; PimpShown = 40; PimpPaintApps(); });
        PimpEl.AppFilters.set(Id, Chip);
        Chips.appendChild(Chip);
    }
    C.Row.append(Search, Chips);
    PimpEl.AppList = PimpMake('div', 'PimpAppList');
    C.Row.appendChild(PimpEl.AppList);
    PimpEl.AppMore = PimpChip('Show more', () => { PimpShown += 40; PimpPaintApps(); });
    PimpEl.AppMore.hidden = true;
    C.Row.appendChild(PimpEl.AppMore);
    Container.appendChild(C.Card);
}

const PimpSet = Key => new Set((PimpState[Key] || '').split(/\s+/).filter(Boolean));

function PimpPaintApps() {
    const List = PimpEl.AppList;
    if (!List) return;
    const Iso = PimpSet('iso'), Boost = PimpSet('boost');
    for (const [Id, Chip] of PimpEl.AppFilters) Chip.classList.toggle('TweakChipActive', Id === PimpFilter);
    const Match = PimpApps.filter(Pkg => {
        if (PimpFilter === 'iso' && !Iso.has(Pkg)) return false;
        if (PimpFilter === 'boost' && !Boost.has(Pkg)) return false;
        if (!PimpSearch) return true;
        return Pkg.toLowerCase().includes(PimpSearch) || (PimpLabels[Pkg] || '').toLowerCase().includes(PimpSearch);
    });
    // saved rules first, then alphabetical
    Match.sort((A, B) => ((Iso.has(B) || Boost.has(B)) - (Iso.has(A) || Boost.has(A))) || (PimpLabels[A] || A).localeCompare(PimpLabels[B] || B));
    List.replaceChildren();
    if (!Match.length) {
        List.appendChild(PimpMake('div', 'TweakDescription PimpEmpty', PimpApps.length ? 'No app matches.' : 'No user apps found (or the root shell is unavailable).'));
    }
    for (const Pkg of Match.slice(0, PimpShown)) {
        const Row = PimpMake('div', 'PimpApp');
        const Img = document.createElement('img');
        Img.className = 'PimpAppIcon';
        Img.alt = '';
        Img.width = Img.height = 36;
        Img.loading = 'lazy';
        Img.decoding = 'async';
        Img.src = `ksu://icon/${Pkg}`;
        Img.addEventListener('error', () => {
            const F = PimpMake('div', 'PimpAppIcon PimpAppFallback', (PimpLabels[Pkg] || Pkg).charAt(0).toUpperCase());
            Img.replaceWith(F);
        }, { once: true });
        const Text = PimpMake('div', 'PimpAppText');
        Text.appendChild(PimpMake('div', 'PimpAppName', PimpLabels[Pkg] || Pkg));
        if (PimpLabels[Pkg]) Text.appendChild(PimpMake('div', 'PimpAppPkg', Pkg));
        const Btns = PimpMake('div', 'PimpAppBtns');
        for (const [Kind, Label, Rules] of [['isolate', 'Block', Iso], ['boost', 'Boost', Boost]]) {
            const B = PimpChip(Label, async () => {
                const On = !B.classList.contains('TweakChipActive');
                B.disabled = true;
                try {
                    await PimpRun('fw', Kind, Pkg, On ? 'on' : 'off');
                    const Key = Kind === 'isolate' ? 'iso' : 'boost';
                    const S = PimpSet(Key);
                    On ? S.add(Pkg) : S.delete(Pkg);
                    PimpState[Key] = [...S].join(' ');
                    B.classList.toggle('TweakChipActive', On);
                    Toast(`${PimpLabels[Pkg] || Pkg} > ${Label} ${On ? 'On' : 'Off'}`);
                } catch (Err) { PimpFail('fw', Err); }
                B.disabled = false;
            });
            B.classList.toggle('TweakChipActive', Rules.has(Pkg));
            B.classList.add('PimpSmall');
            Btns.appendChild(B);
        }
        Row.append(Img, Text, Btns);
        List.appendChild(Row);
    }
    PimpEl.AppMore.hidden = Match.length <= PimpShown;
}

/* ---------- paint + load ---------- */
function PimpPaint() {
    const Id = PimpState.preset || 'default';
    for (const [K, Chip] of PimpEl.PresetChips || []) Chip.classList.toggle('TweakChipActive', K === Id);
    const Meta = PimpPresets.find(P => P[0] === Id);
    if (Meta && PimpEl.PresetDesc) PimpEl.PresetDesc.textContent = Meta[2];
    for (const [K, Input] of PimpEl.Toggles || []) Input.checked = PimpState[`t.${K}`] === 'on';
    PimpPaintTcp();
    if (PimpEl.DnsMain) {
        const Auto = PimpState.dns_auto === 'on';
        PimpEl.DnsAutoSwitch.checked = Auto;
        PimpEl.DnsFields.hidden = !Auto;
        PimpEl.DnsMainCard.hidden = Auto;
        PimpEl.DnsMain.Set(PimpState.dns || 'default');
        PimpEl.DnsWifi.Set(PimpState.dns_wifi || 'default');
        PimpEl.DnsMobile.Set(PimpState.dns_mobile || 'default');
    }
    PimpPaintApps();
}
function PimpRefresh() { PimpPaint(); }

async function PimpLoadLabels(Pkgs) {
    try {
        if (!window.ksu || typeof ksu.getPackagesInfo !== 'function' || !Pkgs.length) return;
        const Raw = ksu.getPackagesInfo(JSON.stringify(Pkgs));
        const Info = typeof Raw === 'string' ? JSON.parse(Raw) : Raw;
        for (const I of Info || []) if (I && I.packageName && I.appLabel) PimpLabels[I.packageName] = I.appLabel;
    } catch (Err) { Log('Pimp:labels', String(Err)); }
}

async function RenderPimp() {
    const Container = document.getElementById('PagePimp');
    if (!Container || PimpEl.Built) return;
    PimpEl.Built = true;
    PimpBuildPresets(Container);
    PimpBuildTcp(Container);
    PimpBuildToggles(Container);
    PimpBuildDns(Container);
    PimpBuildApps(Container);
    const Note = PimpMake('div', 'TweakDescription PimpCredit', 'Ported from PingPimp by STAN (MIT). Changes stay after reboot only when Persistent Tweaks is on in Settings.');
    Container.appendChild(Note);
    PimpPaint();
    const [St, Apps] = await Promise.allSettled([
        PimpRun('state'),
        PimpRun('fw_apps'),
    ]);
    if (St.status === 'fulfilled') {
        PimpState = {};
        for (const L of St.value.split('\n')) {
            const I = L.indexOf('=');
            if (I > 0) PimpState[L.slice(0, I)] = L.slice(I + 1).trim();
        }
    } else Log('Pimp:state', String(St.reason || 'failed'));
    if (Apps.status === 'fulfilled') {
        PimpApps = Apps.value.split('\n').map(L => L.trim().split(/\s+/)[0]).filter(Boolean);
        await PimpLoadLabels(PimpApps);
    }
    PimpPaint();
}
