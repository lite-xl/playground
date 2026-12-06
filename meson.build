project('lite-xl',
    ['c'],
    version : '2.1.7',
    license : 'MIT',
    meson_version : '>= 0.63',
    default_options : [
        'c_std=gnu11'
    ]
)

#===============================================================================
# Project version including git commit if possible
#===============================================================================
version = meson.project_version()

if get_option('buildtype') != 'release'
    git_command = find_program('git', required : false)

    if git_command.found()
        git_commit = run_command(
            [git_command, 'rev-parse', 'HEAD'],
            check : false
        ).stdout().strip()

        if git_commit != ''
            version += ' (git-' + git_commit.substring(0, 8) + ')'
        endif
    endif
endif

#===============================================================================
# Configuration
#===============================================================================
conf_data = configuration_data()
conf_data.set('PROJECT_BUILD_DIR', meson.current_build_dir())
conf_data.set('PROJECT_SOURCE_DIR', meson.current_source_dir())
conf_data.set('PROJECT_VERSION', version)
conf_data.set('PROJECT_ASSEMBLY_VERSION', meson.project_version() + '.0')

#===============================================================================
# Compiler Settings
#===============================================================================
cc = meson.get_compiler('c')

lite_includes = []
lite_cargs = [
    '-DPCRE2_STATIC',
    '-O3',
    '-DLITE_PROJECT_VERSION_STR="@0@"'.format(version)
]
# On macos we need to use the SDL renderer to support retina displays
if get_option('renderer') or host_machine.system() == 'darwin'
    lite_cargs += '-DLITE_USE_SDL_RENDERER'
endif
if get_option('arch_tuple') != ''
    arch_tuple = get_option('arch_tuple')
else
    arch_tuple = '@0@-@1@'.format(target_machine.cpu_family(), target_machine.system())
endif
lite_cargs += '-DLITE_ARCH_TUPLE="@0@"'.format(arch_tuple)

#===============================================================================
# Linker Settings
#===============================================================================
lite_link_args = []
if host_machine.system() == 'darwin'
    lite_link_args += ['-framework', 'CoreServices', '-framework', 'Foundation']
elif host_machine.system() == 'emscripten'
    lite_link_args += [
        '-O3',
        '-s', 'ALLOW_MEMORY_GROWTH=1',
        '-s', 'ENVIRONMENT=web,worker',
        '-s', 'EXIT_RUNTIME=1',
        '-s', 'EXPORTED_FUNCTIONS=_main,_wasm_promise_update_handler',
        '-s', 'FILESYSTEM=1',
        '-s', 'FORCE_FILESYSTEM=1',
        '-s', 'IGNORE_MISSING_MAIN=0',
        '-s', 'INITIAL_HEAP=85983232',
        '-s', 'MODULARIZE=1',
        '-s', 'EXPORT_NAME=LiteXLModule',
        '-s', 'STACK_SIZE=1MB',
        '-s', 'SUPPORT_BIG_ENDIAN=1',
        '-s', 'WASM=1',
        '-s', 'MALLOC=emmalloc',
        '-s', 'EXPORTED_RUNTIME_METHODS=FS,ENV,IDBFS,cwrap',
        '-s', 'DEFAULT_LIBRARY_FUNCS_TO_INCLUDE=$Browser',
        '-lidbfs.js',
        '--minify', '0',
        '--pre-js', meson.current_source_dir() / 'src' / 'pre.js',
    ]
    if get_option('wasm_preload_files')
        lite_link_args += [
            '--preload-file',
            meson.current_source_dir() / 'data@/usr/share/lite-xl/'
        ]
    endif
    if get_option('wasm_debug') != 'none'
        # generates DWARF debug info
        lite_cargs += '-g'
        lite_link_args += '-g'
        if get_option('wasm_debug') == 'sourcemap'
            lite_link_args += ['-gsource-map']
            if get_option('wasm_sourcemap_base') != ''
                lite_link_args += ['--source-map-base', get_option('wasm_sourcemap_base')]
            endif
        endif
    endif
    if get_option('wasm_async') == 'jspi'
        # JSPI must use wasm SJLJ
        lite_cargs += '-sSUPPORT_LONGJMP=wasm'
        lite_link_args += ['-s', 'JSPI=1', '-s', 'SUPPORT_LONGJMP=wasm']
    else
        lite_link_args += ['-s', 'ASYNCIFY=1']
    endif
    if get_option('wasm_asyncify_advise')
        lite_link_args += ['-s', 'ASYNCIFY_ADVISE=1']
    endif
endif
#===============================================================================
# Install Configuration
#===============================================================================
if get_option('portable') or host_machine.system() == 'windows' or host_machine.system() == 'emscripten'
    lite_bindir = '/'
    lite_docdir = '/doc'
    lite_datadir = '/data'
    lpm_userdir = 'data'
    lpm_install_dir = '/'
    configure_file(
        input: 'resources' / 'windows' / 'lite-xl.exe.manifest.in',
        output: 'lite-xl.exe.manifest',
        configuration: conf_data
    )
elif get_option('bundle') and host_machine.system() == 'darwin'
    lite_cargs += '-DMACOS_USE_BUNDLE'
    lite_bindir = 'Contents' / 'MacOS'
    lite_docdir = 'Contents' / 'Resources'
    lite_datadir = 'Contents' / 'Resources'
    lpm_userdir = 'Resources'
    lpm_install_dir = 'Contents'
    conf_data.set(
        'CURRENT_YEAR',
        run_command('date', '+%Y', capture: true).stdout().strip()
    )
    install_data('resources' / 'icons' / 'icon.icns', install_dir : 'Contents' / 'Resources')
    configure_file(
        input : 'resources' / 'macos' / 'Info.plist.in',
        output : 'Info.plist',
        configuration : conf_data,
        install : true,
        install_dir : 'Contents'
    )
else
    lite_bindir = 'bin'
    lite_docdir = get_option('datadir') / 'doc' / 'lite-xl'
    lite_datadir = get_option('datadir') / 'lite-xl'
    lpm_userdir = 'lite-xl'
    lpm_install_dir = get_option('datadir')
    if host_machine.system() == 'linux'
        git_command = find_program('git', required : false)

        if git_command.found()
            git_tags = run_command(
                [git_command, 'tag', '-l', '--sort=-version:refname', '--format=%(refname:strip=2) %(creatordate:short)'],
                check : false
            ).stdout().split('\n')

            releases = []

            foreach tag : git_tags
                taga = tag.split(' ')
                if taga.length() != 2
                    continue
                endif

                ref = taga[0]
                date = taga[1]
                if not ref.startswith('v') or ref.contains('-')
                    continue
                endif

                if ref.startswith('v1.0')
                    # releases 1.01 to 1.09 used an invalid versioning scheme so we ignore them
                    continue
                endif

                releases += '<release version="@0@" date="@1@" />'.format(ref, date)
            endforeach

            releases_tag = ''
            if releases.length() > 0
                releases_tag = '<releases>\n@0@\n</releases>'.format('\n'.join(releases))
            endif

            conf_data.set('METAINFO_RELEASES', releases_tag)
        else
            conf_data.set('METAINFO_RELEASES', '')
        endif

        install_data('resources' / 'icons' / 'lite-xl.svg',
            install_dir : get_option('datadir') / 'icons' / 'hicolor' / 'scalable' / 'apps'
        )
        install_data('resources' / 'linux' / 'com.lite_xl.LiteXL.desktop',
            install_dir : get_option('datadir') / 'applications'
        )
        configure_file(
            input : 'resources' / 'linux' / 'com.lite_xl.LiteXL.metainfo.xml.in',
            output : 'com.lite_xl.LiteXL.metainfo.xml',
            configuration : conf_data,
            install : true,
            install_dir : 'share/metainfo'
        )
    endif
endif

excluded_plugins = []

if host_machine.system() != 'emscripten'
    excluded_plugins += [
        'wasm_add_project_folder.lua',
        'wasm_borderless.lua',
        'wasm_files.lua',
        'wasm_input.lua',
        'wasm_sync.lua',
        'wasm_treeview.lua',
        'wasm_workspace.lua'
    ]
endif

install_data('licenses' / 'licenses.md', install_dir : lite_docdir)

if host_machine.system() != 'emscripten'
    install_subdir('docs' / 'api' , install_dir : lite_datadir, strip_directory: true)
endif
install_subdir('data' / 'core' , install_dir : lite_datadir, exclude_files : 'start.lua')
foreach data_module : ['fonts', 'plugins', 'colors']
    install_subdir(join_paths('data', data_module), install_dir : lite_datadir, exclude_files: excluded_plugins)
endforeach

configure_file(
    input : 'data' / 'core' / 'start.lua',
    output : 'start.lua',
    configuration : conf_data,
    install_dir : join_paths(lite_datadir, 'core'),
)

if get_option('wasm_debug') == 'sourcemap'
    install_subdir(
        'src',
        exclude_files: ['meson.build', 'bundle_open.m'],
        install_dir: lite_bindir,
    )
    subproject_excludes = [
        'freetype2.wrap',
        'lua.wrap',
        'pcre2.wrap',
        'packagefiles',
        'packagecache',
    ]
    install_subdir(
        'subprojects',
        exclude_files: subproject_excludes,
        install_dir: lite_bindir,
    )
endif

if not get_option('source-only')
    subdir('scripts')
    if host_machine.system() == 'emscripten' and get_option('wasm_build_bundle')
        plugins_target = []
        plugins_bundle_inc = []
        if get_option('wasm_install_plugins').length() > 0
            lpm_exe = find_program('lpm')
            lpm_cache_dir = 'lpm_cache'
            lpm_user_dir = 'lpm_user'
            lpm_args = [
                lpm_exe,
                '--cachedir', lpm_cache_dir,
                '--userdir', lpm_user_dir,
                '--datadir', meson.current_source_dir() / 'data',
                '--assume-yes',
                'install',
                get_option('wasm_install_plugins')
            ]
            
            plugins_target = custom_target(
                'plugins',
                command: lpm_args,
                input: ['meson.build'],
                output: [lpm_user_dir],
            )
            plugins_bundle_inc = ['--include-path', lpm_user_dir]
        endif

        bundle_js_name = 'lite-xl-files.js'
        bundle_dat_name = 'lite-xl-files.json'

        bundler_common_args = [
            '--start-lua', 'start.lua',
            '--prefix', '/usr/share/lite-xl',
            '--include-path', meson.current_source_dir(), meson.current_source_dir() / 'welcome.md',
            '--include-path', meson.current_source_dir() / 'data',
        ]

        foreach data_module : ['fonts', 'plugins', 'colors', 'core']
            bundler_common_args += meson.current_source_dir() / 'data' / data_module
        endforeach
        bundler_common_args += plugins_bundle_inc

        bundle_secondary_args = [
            wasm_bundler_exe,
            '--metafile', '@OUTPUT0@',
            bundler_common_args
        ]
        bundle_metafile = custom_target(
            bundle_js_name + '.meta',
            command: bundle_secondary_args,
            input: ['meson.build'],
            output: [bundle_js_name + '.meta'],
            depends: [plugins_target],
            build_always_stale: true
        )

        bundle_args = [
            wasm_bundler_exe,
            '--bundle',
            '--bundle-js', '@OUTPUT0@',
            '--bundle-dat', '@OUTPUT1@',
            '--metafile', '@OUTPUT0@.meta',
            bundler_common_args,
        ]

        bundle_target = custom_target(
            bundle_js_name,
            command: bundle_args,
            input: ['meson.build'],
            output: [bundle_js_name, bundle_dat_name],
            depends: [bundle_metafile, plugins_target],
            install: true,
            install_dir: [false, lite_bindir],
        )
    endif
    subdir('src')
    subdir('data')
    if host_machine.system() == 'emscripten'
        subdir('shell')
    endif
endif
