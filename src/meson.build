lite_sources = [
    'api/api.c',
    'api/renderer.c',
    'api/renwindow.c',
    'api/regex.c',
    'api/system.c',
    'api/process.c',
    'api/utf8.c',
    'arena_allocator.c',
    'custom_events.c',
    'renderer.c',
    'renwindow.c',
    'rencache.c',
    'main.c',
]

if host_machine.system() == 'emscripten'
    lite_sources += 'api/wasm.c'
endif

#===============================================================================
# Dependencies
#===============================================================================
libm = cc.find_library('m', required : false)
libdl = cc.find_library('dl', required : false)

default_fallback_options = ['warning_level=0', 'werror=false']

# Lua has no official .pc file
# so distros come up with their own names
lua_names = [
    'lua5.4', # Debian
    'lua-5.4', # FreeBSD
    'lua',    # Fedora
]

if get_option('use_system_lua')
    foreach lua : lua_names
        last_lua = (lua == lua_names[-1] or get_option('wrap_mode') == 'forcefallback')
        lua_dep = dependency(lua, required : false,
        )
        if lua_dep.found()
            break
        endif

        if last_lua
            # If we could not find lua on the system and fallbacks are disabled
            # try the compiler as a last ditch effort, since Lua has no official
            # pkg-config support.
            lua_dep = cc.find_library('lua', required : true)
        endif
    endforeach
else
    lua_dep = dependency('', fallback: ['lua', 'lua_dep'], required : true,
        default_options: default_fallback_options + ['default_library=static', 'line_editing=disabled', 'interpreter=false']
    )
endif

pcre2_options = ['default_library=static', 'grep=false', 'test=false']
if host_machine.system() == 'emscripten'
    pcre2_options += ['jit=disabled', 'jit_sealloc=disabled']
endif

pcre2_dep = dependency('libpcre2-8', fallback: ['pcre2', 'libpcre2_8'],
    default_options: default_fallback_options + pcre2_options
)

freetype_dep = dependency('freetype2', fallback: ['freetype2', 'freetype_dep'],
    default_options: default_fallback_options + ['default_library=static', 'zlib=disabled', 'bzip2=disabled', 'png=disabled', 'harfbuzz=disabled', 'brotli=disabled']
)


if host_machine.system() == 'emscripten'
    # TODO(unverified): requires an Emscripten release that ships the SDL3 port
    sdl_dep = declare_dependency(
        compile_args: ['--use-port=sdl3'],
        link_args: ['--use-port=sdl3'],
    )
else
    sdl_dep = dependency('sdl3', static: true)
endif

lite_deps = [lua_dep, sdl_dep, freetype_dep, pcre2_dep, libm, libdl]

lite_sources += 'api/dirmonitor.c'
# dirmonitor backend
if get_option('dirmonitor_backend') == ''
    if cc.has_function('inotify_init', prefix : '#include<sys/inotify.h>')
        dirmonitor_backend = 'inotify'
    elif host_machine.system() == 'darwin' and cc.check_header('CoreServices/CoreServices.h')
        dirmonitor_backend = 'fsevents'
    elif cc.has_function('kqueue', prefix : '#include<sys/event.h>')
        dirmonitor_backend = 'kqueue'
    elif cc.has_function('create_inode_watcher', prefix : '#include<fcntl.h>')
        dirmonitor_backend = 'inodewatcher'
    elif dependency('libkqueue', required : false).found()
        dirmonitor_backend = 'kqueue'
    elif host_machine.system() == 'windows'
        dirmonitor_backend = 'win32'
    else
        dirmonitor_backend = 'dummy'
        warning('no suitable backend found, defaulting to dummy backend')
    endif
else
    dirmonitor_backend = get_option('dirmonitor_backend')
endif

if dirmonitor_backend == 'inotify'
    lite_sources += 'api' / 'dirmonitor' / 'inotify.c'
elif dirmonitor_backend == 'fsevents'
    lite_sources += 'api' / 'dirmonitor' / 'fsevents.c'
elif dirmonitor_backend == 'kqueue'
    lite_sources += 'api' / 'dirmonitor' / 'kqueue.c'
    libkqueue_dep = dependency('libkqueue', required : false)
    if libkqueue_dep.found()
        lite_deps += libkqueue_dep
    endif
elif dirmonitor_backend == 'inodewatcher'
    add_languages('cpp')
    lite_sources += 'api' / 'dirmonitor' / 'inodewatcher.cpp'
elif dirmonitor_backend == 'win32'
    lite_sources += 'api' / 'dirmonitor' / 'win32.c'
else
    lite_sources += 'api' / 'dirmonitor' / 'dummy.c'
endif

message('dirmonitor_backend: @0@'.format(dirmonitor_backend))

lite_rc = []
if host_machine.system() == 'windows'
    windows = import('windows')
    lite_rc += windows.compile_resources('..' / 'resources' / 'icons' / 'icon.rc')
    lite_rc += windows.compile_resources('..' / 'resources' / 'windows' / 'manifest.rc')
elif host_machine.system() == 'darwin'
    add_languages('objc')
    lite_sources += 'bundle_open.m'
endif

lite_includes += include_directories('.')

lite_exe = executable('lite-xl',
    lite_sources + lite_rc,
    extra_files: ['pre.js'],
    include_directories: lite_includes,
    dependencies: lite_deps,
    c_args: lite_cargs,
    objc_args: lite_cargs,
    link_args: lite_link_args,
    install_dir: lite_bindir,
    install: get_option('wasm_debug') == 'none' or get_option('wasm_debug') == 'dwarf',
    win_subsystem: 'windows',
)

if get_option('wasm_debug') == 'sourcemap'
    python_exe = find_program('python3', 'python')
    emstrip_exe = find_program('emstrip')
    custom_target(
        'lite-xl-stripped',
        command: [emstrip_exe, '--strip-all', '@OUTPUT0@'],
        input: 'meson.build',
        output: 'lite-xl.wasm',
        depends: [lite_exe],
        install: true,
        install_dir: lite_bindir,
    )


    sourcemap_fixer_args = [
        sourcemap_fixer_exe,
        '@OUTPUT0@',
    ]
    if get_option('wasm_sourcemap_base') != ''
        # used to work around ../.. in the generated sourcemaps
        sourcemap_fixer_args += get_option('wasm_sourcemap_base') / 'a/b'
    else
        sourcemap_fixer_args += ''
    endif

    custom_target(
        'lite-xl.wasm.map',
        command: sourcemap_fixer_args,
        input: 'meson.build',
        output: 'lite-xl.wasm.map',
        depends: [lite_exe],
        install: true,
        install_dir: lite_bindir,
    )
endif