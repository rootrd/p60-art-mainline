savedcmd_p60thp_input.o := clang -Wp,-MMD,./.p60thp_input.o.d -nostdinc -I/root/linux-sm8450-liuqin/arch/arm64/include -I/root/linux-sm8450-liuqin/arch/arm64/include/generated -I/root/linux-sm8450-liuqin/include -I/root/linux-sm8450-liuqin/include -I/root/linux-sm8450-liuqin/arch/arm64/include/uapi -I/root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi -I/root/linux-sm8450-liuqin/include/uapi -I/root/linux-sm8450-liuqin/include/generated/uapi -include /root/linux-sm8450-liuqin/include/linux/compiler-version.h -include /root/linux-sm8450-liuqin/include/linux/kconfig.h -include /root/linux-sm8450-liuqin/include/linux/compiler_types.h -D__KERNEL__ --target=aarch64-linux-gnu -fintegrated-as -Werror=unknown-warning-option -Werror=ignored-optimization-argument -Werror=option-ignored -Werror=unused-command-line-argument -mlittle-endian -DKASAN_SHADOW_SCALE_SHIFT= -std=gnu11 -fshort-wchar -funsigned-char -fno-common -fno-PIE -fno-strict-aliasing -mgeneral-regs-only -DCONFIG_CC_HAS_K_CONSTRAINT=1 -Wno-psabi -fno-asynchronous-unwind-tables -fno-unwind-tables -mbranch-protection=pac-ret+bti -Wa,-march=armv8.5-a -DARM64_ASM_ARCH='"armv8.5-a"' -DKASAN_SHADOW_SCALE_SHIFT= -fno-delete-null-pointer-checks -O2 -fstack-protector-strong -fno-omit-frame-pointer -fno-optimize-sibling-calls -ftrivial-auto-var-init=zero -fno-stack-clash-protection -falign-functions=4 -fstrict-flex-arrays=3 -fno-strict-overflow -fno-stack-check -fno-builtin-wcslen -Wall -Wextra -Wundef -Werror=implicit-function-declaration -Werror=implicit-int -Werror=return-type -Werror=strict-prototypes -Wno-format-security -Wno-trigraphs -Wno-frame-address -Wno-address-of-packed-member -Wmissing-declarations -Wmissing-prototypes -Wframe-larger-than=2048 -Wno-gnu -Wno-format-overflow-non-kprintf -Wno-format-truncation-non-kprintf -Wno-pointer-sign -Wcast-function-type -Wimplicit-fallthrough -Werror=date-time -Werror=incompatible-pointer-types -Wenum-conversion -Wunused -Wno-unused-but-set-variable -Wno-unused-const-variable -Wno-format-overflow -Wno-override-init -Wno-pointer-to-enum-cast -Wno-tautological-constant-out-of-range-compare -Wno-unaligned-access -Wno-enum-compare-conditional -Wno-missing-field-initializers -Wno-type-limits -Wno-shift-negative-value -Wno-enum-enum-conversion -Wno-sign-compare -Wno-unused-parameter -g -fno-var-tracking -mstack-protector-guard=sysreg -mstack-protector-guard-reg=sp_el0 -mstack-protector-guard-offset=1240  -DMODULE  -DKBUILD_BASENAME='"p60thp_input"' -DKBUILD_MODNAME='"p60thp_input"' -D__KBUILD_MODNAME=kmod_p60thp_input -c -o p60thp_input.o p60thp_input.c  

source_p60thp_input.o := p60thp_input.c

deps_p60thp_input.o := \
  /root/linux-sm8450-liuqin/include/linux/compiler-version.h \
    $(wildcard include/config/CC_VERSION_TEXT) \
  /root/linux-sm8450-liuqin/include/linux/kconfig.h \
    $(wildcard include/config/CPU_BIG_ENDIAN) \
    $(wildcard include/config/BOOGER) \
    $(wildcard include/config/FOO) \
  /root/linux-sm8450-liuqin/include/linux/compiler_types.h \
    $(wildcard include/config/DEBUG_INFO_BTF) \
    $(wildcard include/config/PAHOLE_HAS_BTF_TAG) \
    $(wildcard include/config/FUNCTION_ALIGNMENT) \
    $(wildcard include/config/CC_HAS_SANE_FUNCTION_ALIGNMENT) \
    $(wildcard include/config/X86_64) \
    $(wildcard include/config/ARM64) \
    $(wildcard include/config/LD_DEAD_CODE_DATA_ELIMINATION) \
    $(wildcard include/config/LTO_CLANG) \
    $(wildcard include/config/HAVE_ARCH_COMPILER_H) \
    $(wildcard include/config/CC_HAS_COUNTED_BY) \
    $(wildcard include/config/CC_HAS_MULTIDIMENSIONAL_NONSTRING) \
    $(wildcard include/config/UBSAN_INTEGER_WRAP) \
    $(wildcard include/config/CC_HAS_ASM_INLINE) \
  /root/linux-sm8450-liuqin/include/linux/compiler_attributes.h \
  /root/linux-sm8450-liuqin/include/linux/compiler-clang.h \
    $(wildcard include/config/ARCH_USE_BUILTIN_BSWAP) \
    $(wildcard include/config/CC_HAS_TYPEOF_UNQUAL) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/compiler.h \
    $(wildcard include/config/ARM64_PTR_AUTH_KERNEL) \
    $(wildcard include/config/ARM64_PTR_AUTH) \
    $(wildcard include/config/BUILTIN_RETURN_ADDRESS_STRIPS_PAC) \
  /root/linux-sm8450-liuqin/include/linux/module.h \
    $(wildcard include/config/MODULES) \
    $(wildcard include/config/SYSFS) \
    $(wildcard include/config/MODULES_TREE_LOOKUP) \
    $(wildcard include/config/LIVEPATCH) \
    $(wildcard include/config/STACKTRACE_BUILD_ID) \
    $(wildcard include/config/ARCH_USES_CFI_TRAPS) \
    $(wildcard include/config/MODULE_SIG) \
    $(wildcard include/config/GENERIC_BUG) \
    $(wildcard include/config/KALLSYMS) \
    $(wildcard include/config/SMP) \
    $(wildcard include/config/TRACEPOINTS) \
    $(wildcard include/config/TREE_SRCU) \
    $(wildcard include/config/BPF_EVENTS) \
    $(wildcard include/config/DEBUG_INFO_BTF_MODULES) \
    $(wildcard include/config/JUMP_LABEL) \
    $(wildcard include/config/TRACING) \
    $(wildcard include/config/EVENT_TRACING) \
    $(wildcard include/config/DYNAMIC_FTRACE) \
    $(wildcard include/config/KPROBES) \
    $(wildcard include/config/HAVE_STATIC_CALL_INLINE) \
    $(wildcard include/config/KUNIT) \
    $(wildcard include/config/PRINTK_INDEX) \
    $(wildcard include/config/MODULE_UNLOAD) \
    $(wildcard include/config/CONSTRUCTORS) \
    $(wildcard include/config/FUNCTION_ERROR_INJECTION) \
    $(wildcard include/config/DYNAMIC_DEBUG_CORE) \
    $(wildcard include/config/MITIGATION_RETPOLINE) \
  /root/linux-sm8450-liuqin/include/linux/list.h \
    $(wildcard include/config/LIST_HARDENED) \
    $(wildcard include/config/DEBUG_LIST) \
  /root/linux-sm8450-liuqin/include/linux/container_of.h \
  /root/linux-sm8450-liuqin/include/linux/build_bug.h \
  /root/linux-sm8450-liuqin/include/linux/compiler.h \
    $(wildcard include/config/TRACE_BRANCH_PROFILING) \
    $(wildcard include/config/PROFILE_ALL_BRANCHES) \
    $(wildcard include/config/OBJTOOL) \
    $(wildcard include/config/CFI_CLANG) \
    $(wildcard include/config/64BIT) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/rwonce.h \
    $(wildcard include/config/LTO) \
  /root/linux-sm8450-liuqin/include/asm-generic/rwonce.h \
  /root/linux-sm8450-liuqin/include/linux/kasan-checks.h \
    $(wildcard include/config/KASAN_GENERIC) \
    $(wildcard include/config/KASAN_SW_TAGS) \
  /root/linux-sm8450-liuqin/include/linux/types.h \
    $(wildcard include/config/HAVE_UID16) \
    $(wildcard include/config/UID16) \
    $(wildcard include/config/ARCH_DMA_ADDR_T_64BIT) \
    $(wildcard include/config/PHYS_ADDR_T_64BIT) \
    $(wildcard include/config/ARCH_32BIT_USTAT_F_TINODE) \
  /root/linux-sm8450-liuqin/include/uapi/linux/types.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/types.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/types.h \
  /root/linux-sm8450-liuqin/include/asm-generic/int-ll64.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/int-ll64.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/bitsperlong.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitsperlong.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/bitsperlong.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/posix_types.h \
  /root/linux-sm8450-liuqin/include/linux/stddef.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/stddef.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/posix_types.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/posix_types.h \
  /root/linux-sm8450-liuqin/include/linux/kcsan-checks.h \
    $(wildcard include/config/KCSAN) \
    $(wildcard include/config/KCSAN_WEAK_MEMORY) \
    $(wildcard include/config/KCSAN_IGNORE_ATOMICS) \
  /root/linux-sm8450-liuqin/include/linux/poison.h \
    $(wildcard include/config/ILLEGAL_POINTER_VALUE) \
  /root/linux-sm8450-liuqin/include/linux/const.h \
  /root/linux-sm8450-liuqin/include/vdso/const.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/const.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/barrier.h \
    $(wildcard include/config/ARM64_PSEUDO_NMI) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/alternative-macros.h \
  /root/linux-sm8450-liuqin/include/vdso/bits.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/cpucaps.h \
    $(wildcard include/config/ARM64_PAN) \
    $(wildcard include/config/ARM64_EPAN) \
    $(wildcard include/config/ARM64_SVE) \
    $(wildcard include/config/ARM64_SME) \
    $(wildcard include/config/ARM64_CNP) \
    $(wildcard include/config/ARM64_MTE) \
    $(wildcard include/config/ARM64_BTI) \
    $(wildcard include/config/ARM64_TLB_RANGE) \
    $(wildcard include/config/ARM64_POE) \
    $(wildcard include/config/ARM64_GCS) \
    $(wildcard include/config/ARM64_HAFT) \
    $(wildcard include/config/UNMAP_KERNEL_AT_EL0) \
    $(wildcard include/config/ARM64_ERRATUM_843419) \
    $(wildcard include/config/ARM64_ERRATUM_1742098) \
    $(wildcard include/config/ARM64_ERRATUM_2645198) \
    $(wildcard include/config/ARM64_ERRATUM_2658417) \
    $(wildcard include/config/CAVIUM_ERRATUM_23154) \
    $(wildcard include/config/NVIDIA_CARMEL_CNP_ERRATUM) \
    $(wildcard include/config/ARM64_WORKAROUND_REPEAT_TLBI) \
    $(wildcard include/config/ARM64_ERRATUM_3194386) \
    $(wildcard include/config/HW_PERF_EVENTS) \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/cpucap-defs.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/insn-def.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/brk-imm.h \
  /root/linux-sm8450-liuqin/include/linux/stringify.h \
  /root/linux-sm8450-liuqin/include/asm-generic/barrier.h \
  /root/linux-sm8450-liuqin/include/linux/stat.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/stat.h \
    $(wildcard include/config/COMPAT) \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/stat.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/stat.h \
  /root/linux-sm8450-liuqin/include/linux/time.h \
    $(wildcard include/config/POSIX_TIMERS) \
  /root/linux-sm8450-liuqin/include/linux/cache.h \
    $(wildcard include/config/ARCH_HAS_CACHE_LINE_SIZE) \
  /root/linux-sm8450-liuqin/include/uapi/linux/kernel.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/sysinfo.h \
  /root/linux-sm8450-liuqin/include/vdso/cache.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/cache.h \
    $(wildcard include/config/KASAN_HW_TAGS) \
  /root/linux-sm8450-liuqin/include/linux/bitops.h \
  /root/linux-sm8450-liuqin/include/linux/bits.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/bits.h \
  /root/linux-sm8450-liuqin/include/linux/overflow.h \
  /root/linux-sm8450-liuqin/include/linux/limits.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/limits.h \
  /root/linux-sm8450-liuqin/include/vdso/limits.h \
  /root/linux-sm8450-liuqin/include/linux/typecheck.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/generic-non-atomic.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/bitops.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/builtin-__ffs.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/builtin-ffs.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/builtin-__fls.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/builtin-fls.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/ffz.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/fls64.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/sched.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/hweight.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/arch_hweight.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/const_hweight.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/atomic.h \
  /root/linux-sm8450-liuqin/include/linux/atomic.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/atomic.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/cmpxchg.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/lse.h \
    $(wildcard include/config/ARM64_LSE_ATOMICS) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/atomic_ll_sc.h \
    $(wildcard include/config/CC_HAS_K_CONSTRAINT) \
  /root/linux-sm8450-liuqin/include/linux/export.h \
    $(wildcard include/config/MODVERSIONS) \
    $(wildcard include/config/GENDWARFKSYMS) \
  /root/linux-sm8450-liuqin/include/linux/linkage.h \
    $(wildcard include/config/ARCH_USE_SYM_ANNOTATIONS) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/linkage.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/alternative.h \
  /root/linux-sm8450-liuqin/include/linux/init.h \
    $(wildcard include/config/MEMORY_HOTPLUG) \
    $(wildcard include/config/HAVE_ARCH_PREL32_RELOCATIONS) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/atomic_lse.h \
  /root/linux-sm8450-liuqin/include/linux/atomic/atomic-arch-fallback.h \
    $(wildcard include/config/GENERIC_ATOMIC64) \
  /root/linux-sm8450-liuqin/include/linux/atomic/atomic-long.h \
  /root/linux-sm8450-liuqin/include/linux/atomic/atomic-instrumented.h \
  /root/linux-sm8450-liuqin/include/linux/instrumented.h \
  /root/linux-sm8450-liuqin/include/linux/kmsan-checks.h \
    $(wildcard include/config/KMSAN) \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/instrumented-atomic.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/lock.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/instrumented-lock.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/non-atomic.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/non-instrumented-non-atomic.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/le.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/byteorder.h \
  /root/linux-sm8450-liuqin/include/linux/byteorder/little_endian.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/byteorder/little_endian.h \
  /root/linux-sm8450-liuqin/include/linux/swab.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/swab.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/swab.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/swab.h \
  /root/linux-sm8450-liuqin/include/linux/byteorder/generic.h \
  /root/linux-sm8450-liuqin/include/asm-generic/bitops/ext2-atomic-setbit.h \
  /root/linux-sm8450-liuqin/include/linux/kasan-enabled.h \
    $(wildcard include/config/KASAN) \
  /root/linux-sm8450-liuqin/include/linux/static_key.h \
  /root/linux-sm8450-liuqin/include/linux/jump_label.h \
    $(wildcard include/config/HAVE_ARCH_JUMP_LABEL_RELATIVE) \
  /root/linux-sm8450-liuqin/include/linux/cleanup.h \
  /root/linux-sm8450-liuqin/include/linux/err.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/errno.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/errno.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/errno-base.h \
  /root/linux-sm8450-liuqin/include/linux/args.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/jump_label.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/insn.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/cputype.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/sysreg.h \
    $(wildcard include/config/BROKEN_GAS_INST) \
    $(wildcard include/config/ARM64_PA_BITS_52) \
    $(wildcard include/config/ARM64_4K_PAGES) \
    $(wildcard include/config/ARM64_16K_PAGES) \
    $(wildcard include/config/ARM64_64K_PAGES) \
    $(wildcard include/config/AMPERE_ERRATUM_AC04_CPU_23) \
  /root/linux-sm8450-liuqin/include/linux/kasan-tags.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/gpr-num.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/sysreg-defs.h \
  /root/linux-sm8450-liuqin/include/linux/bitfield.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/mte-def.h \
  /root/linux-sm8450-liuqin/include/linux/math64.h \
    $(wildcard include/config/ARCH_SUPPORTS_INT128) \
  /root/linux-sm8450-liuqin/include/linux/math.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/div64.h \
  /root/linux-sm8450-liuqin/include/asm-generic/div64.h \
    $(wildcard include/config/CC_OPTIMIZE_FOR_PERFORMANCE) \
  /root/linux-sm8450-liuqin/include/vdso/math64.h \
  /root/linux-sm8450-liuqin/include/linux/time64.h \
  /root/linux-sm8450-liuqin/include/vdso/time64.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/time.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/time_types.h \
  /root/linux-sm8450-liuqin/include/linux/time32.h \
  /root/linux-sm8450-liuqin/include/linux/timex.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/timex.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/param.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/param.h \
  /root/linux-sm8450-liuqin/include/asm-generic/param.h \
    $(wildcard include/config/HZ) \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/param.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/timex.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/arch_timer.h \
    $(wildcard include/config/ARM_ARCH_TIMER_OOL_WORKAROUND) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/hwcap.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/hwcap.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/cpufeature.h \
    $(wildcard include/config/ARM64_SW_TTBR0_PAN) \
    $(wildcard include/config/ARM64_DEBUG_PRIORITY_MASKING) \
    $(wildcard include/config/ARM64_BTI_KERNEL) \
    $(wildcard include/config/ARM64_PA_BITS) \
    $(wildcard include/config/ARM64_HW_AFDBM) \
    $(wildcard include/config/ARM64_AMU_EXTN) \
    $(wildcard include/config/ARM64_LPA2) \
  /root/linux-sm8450-liuqin/include/linux/bug.h \
    $(wildcard include/config/PRINTK) \
    $(wildcard include/config/BUG_ON_DATA_CORRUPTION) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/bug.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/asm-bug.h \
    $(wildcard include/config/DEBUG_BUGVERBOSE) \
  /root/linux-sm8450-liuqin/include/asm-generic/bug.h \
    $(wildcard include/config/BUG) \
    $(wildcard include/config/GENERIC_BUG_RELATIVE_POINTERS) \
  /root/linux-sm8450-liuqin/include/linux/instrumentation.h \
    $(wildcard include/config/NOINSTR_VALIDATION) \
  /root/linux-sm8450-liuqin/include/linux/once_lite.h \
  /root/linux-sm8450-liuqin/include/linux/panic.h \
    $(wildcard include/config/PANIC_TIMEOUT) \
  /root/linux-sm8450-liuqin/include/linux/stdarg.h \
  /root/linux-sm8450-liuqin/include/linux/printk.h \
    $(wildcard include/config/MESSAGE_LOGLEVEL_DEFAULT) \
    $(wildcard include/config/CONSOLE_LOGLEVEL_DEFAULT) \
    $(wildcard include/config/CONSOLE_LOGLEVEL_QUIET) \
    $(wildcard include/config/EARLY_PRINTK) \
    $(wildcard include/config/DYNAMIC_DEBUG) \
  /root/linux-sm8450-liuqin/include/linux/kern_levels.h \
  /root/linux-sm8450-liuqin/include/linux/ratelimit_types.h \
  /root/linux-sm8450-liuqin/include/linux/spinlock_types_raw.h \
    $(wildcard include/config/DEBUG_SPINLOCK) \
    $(wildcard include/config/DEBUG_LOCK_ALLOC) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/spinlock_types.h \
  /root/linux-sm8450-liuqin/include/asm-generic/qspinlock_types.h \
    $(wildcard include/config/NR_CPUS) \
  /root/linux-sm8450-liuqin/include/asm-generic/qrwlock_types.h \
  /root/linux-sm8450-liuqin/include/linux/lockdep_types.h \
    $(wildcard include/config/PROVE_RAW_LOCK_NESTING) \
    $(wildcard include/config/LOCKDEP) \
    $(wildcard include/config/LOCK_STAT) \
  /root/linux-sm8450-liuqin/include/linux/kernel.h \
    $(wildcard include/config/PREEMPT_VOLUNTARY_BUILD) \
    $(wildcard include/config/PREEMPT_DYNAMIC) \
    $(wildcard include/config/HAVE_PREEMPT_DYNAMIC_CALL) \
    $(wildcard include/config/HAVE_PREEMPT_DYNAMIC_KEY) \
    $(wildcard include/config/PREEMPT_) \
    $(wildcard include/config/DEBUG_ATOMIC_SLEEP) \
    $(wildcard include/config/MMU) \
    $(wildcard include/config/PROVE_LOCKING) \
  /root/linux-sm8450-liuqin/include/linux/align.h \
  /root/linux-sm8450-liuqin/include/vdso/align.h \
  /root/linux-sm8450-liuqin/include/linux/array_size.h \
  /root/linux-sm8450-liuqin/include/linux/hex.h \
  /root/linux-sm8450-liuqin/include/linux/kstrtox.h \
  /root/linux-sm8450-liuqin/include/linux/log2.h \
    $(wildcard include/config/ARCH_HAS_ILOG2_U32) \
    $(wildcard include/config/ARCH_HAS_ILOG2_U64) \
  /root/linux-sm8450-liuqin/include/linux/minmax.h \
  /root/linux-sm8450-liuqin/include/linux/sprintf.h \
  /root/linux-sm8450-liuqin/include/linux/static_call_types.h \
    $(wildcard include/config/HAVE_STATIC_CALL) \
  /root/linux-sm8450-liuqin/include/linux/instruction_pointer.h \
  /root/linux-sm8450-liuqin/include/linux/util_macros.h \
    $(wildcard include/config/FOO_SUSPEND) \
  /root/linux-sm8450-liuqin/include/linux/wordpart.h \
  /root/linux-sm8450-liuqin/include/linux/cpumask.h \
    $(wildcard include/config/FORCE_NR_CPUS) \
    $(wildcard include/config/HOTPLUG_CPU) \
    $(wildcard include/config/DEBUG_PER_CPU_MAPS) \
    $(wildcard include/config/CPUMASK_OFFSTACK) \
  /root/linux-sm8450-liuqin/include/linux/bitmap.h \
  /root/linux-sm8450-liuqin/include/linux/errno.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/errno.h \
  /root/linux-sm8450-liuqin/include/linux/find.h \
  /root/linux-sm8450-liuqin/include/linux/string.h \
    $(wildcard include/config/BINARY_PRINTF) \
    $(wildcard include/config/FORTIFY_SOURCE) \
  /root/linux-sm8450-liuqin/include/uapi/linux/string.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/string.h \
    $(wildcard include/config/ARCH_HAS_UACCESS_FLUSHCACHE) \
  /root/linux-sm8450-liuqin/include/linux/bitmap-str.h \
  /root/linux-sm8450-liuqin/include/linux/cpumask_types.h \
  /root/linux-sm8450-liuqin/include/linux/threads.h \
    $(wildcard include/config/BASE_SMALL) \
  /root/linux-sm8450-liuqin/include/linux/gfp_types.h \
    $(wildcard include/config/SLAB_OBJ_EXT) \
  /root/linux-sm8450-liuqin/include/linux/numa.h \
    $(wildcard include/config/NUMA_KEEP_MEMINFO) \
    $(wildcard include/config/NUMA) \
    $(wildcard include/config/HAVE_ARCH_NODE_DEV_GROUP) \
  /root/linux-sm8450-liuqin/include/linux/nodemask.h \
    $(wildcard include/config/HIGHMEM) \
  /root/linux-sm8450-liuqin/include/linux/nodemask_types.h \
    $(wildcard include/config/NODES_SHIFT) \
  /root/linux-sm8450-liuqin/include/linux/random.h \
    $(wildcard include/config/VMGENID) \
  /root/linux-sm8450-liuqin/include/uapi/linux/random.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/ioctl.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/ioctl.h \
  /root/linux-sm8450-liuqin/include/asm-generic/ioctl.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/ioctl.h \
  /root/linux-sm8450-liuqin/include/linux/irqnr.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/irqnr.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/sparsemem.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/pgtable-prot.h \
    $(wildcard include/config/HAVE_ARCH_USERFAULTFD_WP) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/memory.h \
    $(wildcard include/config/ARM64_VA_BITS) \
    $(wildcard include/config/KASAN_SHADOW_OFFSET) \
    $(wildcard include/config/RANDOMIZE_BASE) \
    $(wildcard include/config/DEBUG_VIRTUAL) \
    $(wildcard include/config/EFI) \
    $(wildcard include/config/ARM_GIC_V3_ITS) \
  /root/linux-sm8450-liuqin/include/linux/sizes.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/page-def.h \
  /root/linux-sm8450-liuqin/include/vdso/page.h \
    $(wildcard include/config/PAGE_SHIFT) \
  /root/linux-sm8450-liuqin/include/linux/mmdebug.h \
    $(wildcard include/config/DEBUG_VM) \
    $(wildcard include/config/DEBUG_VM_IRQSOFF) \
    $(wildcard include/config/DEBUG_VM_PGFLAGS) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/boot.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/sections.h \
  /root/linux-sm8450-liuqin/include/asm-generic/sections.h \
    $(wildcard include/config/HAVE_FUNCTION_DESCRIPTORS) \
  /root/linux-sm8450-liuqin/include/asm-generic/memory_model.h \
    $(wildcard include/config/FLATMEM) \
    $(wildcard include/config/SPARSEMEM_VMEMMAP) \
    $(wildcard include/config/SPARSEMEM) \
  /root/linux-sm8450-liuqin/include/linux/pfn.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/pgtable-hwdef.h \
    $(wildcard include/config/PGTABLE_LEVELS) \
    $(wildcard include/config/ARM64_CONT_PTE_SHIFT) \
    $(wildcard include/config/ARM64_CONT_PMD_SHIFT) \
    $(wildcard include/config/ARM64_VA_BITS_52) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/pgtable-types.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/rsi.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/rsi_cmds.h \
  /root/linux-sm8450-liuqin/include/linux/arm-smccc.h \
    $(wildcard include/config/HAVE_ARM_SMCCC) \
    $(wildcard include/config/ARM) \
  /root/linux-sm8450-liuqin/include/linux/uuid.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/rsi_smc.h \
  /root/linux-sm8450-liuqin/include/linux/percpu.h \
    $(wildcard include/config/RANDOM_KMALLOC_CACHES) \
    $(wildcard include/config/PAGE_SIZE_4KB) \
    $(wildcard include/config/NEED_PER_CPU_PAGE_FIRST_CHUNK) \
    $(wildcard include/config/HAVE_SETUP_PER_CPU_AREA) \
  /root/linux-sm8450-liuqin/include/linux/alloc_tag.h \
    $(wildcard include/config/MEM_ALLOC_PROFILING_DEBUG) \
    $(wildcard include/config/MEM_ALLOC_PROFILING) \
    $(wildcard include/config/ARCH_MODULE_NEEDS_WEAK_PER_CPU) \
    $(wildcard include/config/MEM_ALLOC_PROFILING_ENABLED_BY_DEFAULT) \
  /root/linux-sm8450-liuqin/include/linux/codetag.h \
    $(wildcard include/config/CODE_TAGGING) \
  /root/linux-sm8450-liuqin/include/linux/preempt.h \
    $(wildcard include/config/PREEMPT_RT) \
    $(wildcard include/config/PREEMPT_COUNT) \
    $(wildcard include/config/DEBUG_PREEMPT) \
    $(wildcard include/config/TRACE_PREEMPT_TOGGLE) \
    $(wildcard include/config/PREEMPTION) \
    $(wildcard include/config/PREEMPT_NOTIFIERS) \
    $(wildcard include/config/PREEMPT_NONE) \
    $(wildcard include/config/PREEMPT_VOLUNTARY) \
    $(wildcard include/config/PREEMPT) \
    $(wildcard include/config/PREEMPT_LAZY) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/preempt.h \
  /root/linux-sm8450-liuqin/include/linux/thread_info.h \
    $(wildcard include/config/THREAD_INFO_IN_TASK) \
    $(wildcard include/config/GENERIC_ENTRY) \
    $(wildcard include/config/ARCH_HAS_PREEMPT_LAZY) \
    $(wildcard include/config/HAVE_ARCH_WITHIN_STACK_FRAMES) \
    $(wildcard include/config/SH) \
  /root/linux-sm8450-liuqin/include/linux/restart_block.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/current.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/thread_info.h \
    $(wildcard include/config/SHADOW_CALL_STACK) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/stack_pointer.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/percpu.h \
  /root/linux-sm8450-liuqin/include/asm-generic/percpu.h \
  /root/linux-sm8450-liuqin/include/linux/percpu-defs.h \
    $(wildcard include/config/DEBUG_FORCE_WEAK_PER_CPU) \
    $(wildcard include/config/AMD_MEM_ENCRYPT) \
  /root/linux-sm8450-liuqin/include/linux/smp.h \
    $(wildcard include/config/UP_LATE_INIT) \
    $(wildcard include/config/CSD_LOCK_WAIT_DEBUG) \
  /root/linux-sm8450-liuqin/include/linux/smp_types.h \
  /root/linux-sm8450-liuqin/include/linux/llist.h \
    $(wildcard include/config/ARCH_HAVE_NMI_SAFE_CMPXCHG) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/smp.h \
    $(wildcard include/config/ARM64_ACPI_PARKING_PROTOCOL) \
  /root/linux-sm8450-liuqin/include/linux/irqflags.h \
    $(wildcard include/config/TRACE_IRQFLAGS) \
    $(wildcard include/config/IRQSOFF_TRACER) \
    $(wildcard include/config/PREEMPT_TRACER) \
    $(wildcard include/config/DEBUG_IRQFLAGS) \
    $(wildcard include/config/TRACE_IRQFLAGS_SUPPORT) \
  /root/linux-sm8450-liuqin/include/linux/irqflags_types.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/irqflags.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/ptrace.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/ptrace.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/sve_context.h \
  /root/linux-sm8450-liuqin/include/linux/irqchip/arm-gic-v3-prio.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/stacktrace/frame.h \
  /root/linux-sm8450-liuqin/include/linux/sched.h \
    $(wildcard include/config/VIRT_CPU_ACCOUNTING_NATIVE) \
    $(wildcard include/config/SCHED_INFO) \
    $(wildcard include/config/SCHEDSTATS) \
    $(wildcard include/config/SCHED_CORE) \
    $(wildcard include/config/FAIR_GROUP_SCHED) \
    $(wildcard include/config/RT_GROUP_SCHED) \
    $(wildcard include/config/RT_MUTEXES) \
    $(wildcard include/config/UCLAMP_TASK) \
    $(wildcard include/config/UCLAMP_BUCKETS_COUNT) \
    $(wildcard include/config/KMAP_LOCAL) \
    $(wildcard include/config/SCHED_CLASS_EXT) \
    $(wildcard include/config/CGROUP_SCHED) \
    $(wildcard include/config/BLK_DEV_IO_TRACE) \
    $(wildcard include/config/PREEMPT_RCU) \
    $(wildcard include/config/TASKS_RCU) \
    $(wildcard include/config/TASKS_TRACE_RCU) \
    $(wildcard include/config/MEMCG_V1) \
    $(wildcard include/config/LRU_GEN) \
    $(wildcard include/config/COMPAT_BRK) \
    $(wildcard include/config/CGROUPS) \
    $(wildcard include/config/BLK_CGROUP) \
    $(wildcard include/config/PSI) \
    $(wildcard include/config/PAGE_OWNER) \
    $(wildcard include/config/EVENTFD) \
    $(wildcard include/config/ARCH_HAS_CPU_PASID) \
    $(wildcard include/config/X86_BUS_LOCK_DETECT) \
    $(wildcard include/config/TASK_DELAY_ACCT) \
    $(wildcard include/config/STACKPROTECTOR) \
    $(wildcard include/config/ARCH_HAS_SCALED_CPUTIME) \
    $(wildcard include/config/VIRT_CPU_ACCOUNTING_GEN) \
    $(wildcard include/config/NO_HZ_FULL) \
    $(wildcard include/config/POSIX_CPUTIMERS) \
    $(wildcard include/config/POSIX_CPU_TIMERS_TASK_WORK) \
    $(wildcard include/config/KEYS) \
    $(wildcard include/config/SYSVIPC) \
    $(wildcard include/config/DETECT_HUNG_TASK) \
    $(wildcard include/config/IO_URING) \
    $(wildcard include/config/AUDIT) \
    $(wildcard include/config/AUDITSYSCALL) \
    $(wildcard include/config/DETECT_HUNG_TASK_BLOCKER) \
    $(wildcard include/config/UBSAN) \
    $(wildcard include/config/UBSAN_TRAP) \
    $(wildcard include/config/COMPACTION) \
    $(wildcard include/config/TASK_XACCT) \
    $(wildcard include/config/CPUSETS) \
    $(wildcard include/config/X86_CPU_RESCTRL) \
    $(wildcard include/config/FUTEX) \
    $(wildcard include/config/PERF_EVENTS) \
    $(wildcard include/config/NUMA_BALANCING) \
    $(wildcard include/config/RSEQ) \
    $(wildcard include/config/DEBUG_RSEQ) \
    $(wildcard include/config/SCHED_MM_CID) \
    $(wildcard include/config/FAULT_INJECTION) \
    $(wildcard include/config/LATENCYTOP) \
    $(wildcard include/config/FUNCTION_GRAPH_TRACER) \
    $(wildcard include/config/KCOV) \
    $(wildcard include/config/MEMCG) \
    $(wildcard include/config/UPROBES) \
    $(wildcard include/config/BCACHE) \
    $(wildcard include/config/VMAP_STACK) \
    $(wildcard include/config/SECURITY) \
    $(wildcard include/config/BPF_SYSCALL) \
    $(wildcard include/config/KSTACK_ERASE) \
    $(wildcard include/config/KSTACK_ERASE_METRICS) \
    $(wildcard include/config/X86_MCE) \
    $(wildcard include/config/KRETPROBES) \
    $(wildcard include/config/RETHOOK) \
    $(wildcard include/config/ARCH_HAS_PARANOID_L1D_FLUSH) \
    $(wildcard include/config/RV) \
    $(wildcard include/config/RV_PER_TASK_MONITORS) \
    $(wildcard include/config/USER_EVENTS) \
    $(wildcard include/config/UNWIND_USER) \
    $(wildcard include/config/SCHED_PROXY_EXEC) \
  /root/linux-sm8450-liuqin/include/uapi/linux/sched.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/processor.h \
    $(wildcard include/config/KUSER_HELPERS) \
    $(wildcard include/config/ARM64_FORCE_52BIT) \
    $(wildcard include/config/HAVE_HW_BREAKPOINT) \
    $(wildcard include/config/ARM64_TAGGED_ADDR_ABI) \
  /root/linux-sm8450-liuqin/include/vdso/processor.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/vdso/processor.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/hw_breakpoint.h \
    $(wildcard include/config/CPU_PM) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/virt.h \
    $(wildcard include/config/KVM) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/kasan.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/mte-kasan.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/pointer_auth.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/prctl.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/spectre.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/fpsimd.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/sigcontext.h \
  /root/linux-sm8450-liuqin/include/linux/pid_types.h \
  /root/linux-sm8450-liuqin/include/linux/sem_types.h \
  /root/linux-sm8450-liuqin/include/linux/shm.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/page.h \
  /root/linux-sm8450-liuqin/include/linux/personality.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/personality.h \
  /root/linux-sm8450-liuqin/include/asm-generic/getorder.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/shmparam.h \
  /root/linux-sm8450-liuqin/include/asm-generic/shmparam.h \
  /root/linux-sm8450-liuqin/include/linux/kmsan_types.h \
  /root/linux-sm8450-liuqin/include/linux/mutex_types.h \
    $(wildcard include/config/MUTEX_SPIN_ON_OWNER) \
    $(wildcard include/config/DEBUG_MUTEXES) \
  /root/linux-sm8450-liuqin/include/linux/osq_lock.h \
  /root/linux-sm8450-liuqin/include/linux/spinlock_types.h \
  /root/linux-sm8450-liuqin/include/linux/rwlock_types.h \
  /root/linux-sm8450-liuqin/include/linux/plist_types.h \
  /root/linux-sm8450-liuqin/include/linux/hrtimer_types.h \
  /root/linux-sm8450-liuqin/include/linux/timerqueue_types.h \
  /root/linux-sm8450-liuqin/include/linux/rbtree_types.h \
  /root/linux-sm8450-liuqin/include/linux/timer_types.h \
  /root/linux-sm8450-liuqin/include/linux/seccomp_types.h \
    $(wildcard include/config/SECCOMP) \
  /root/linux-sm8450-liuqin/include/linux/refcount_types.h \
  /root/linux-sm8450-liuqin/include/linux/resource.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/resource.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/resource.h \
  /root/linux-sm8450-liuqin/include/asm-generic/resource.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/resource.h \
  /root/linux-sm8450-liuqin/include/linux/latencytop.h \
  /root/linux-sm8450-liuqin/include/linux/sched/prio.h \
  /root/linux-sm8450-liuqin/include/linux/sched/types.h \
  /root/linux-sm8450-liuqin/include/linux/signal_types.h \
    $(wildcard include/config/OLD_SIGACTION) \
  /root/linux-sm8450-liuqin/include/uapi/linux/signal.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/signal.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/signal.h \
  /root/linux-sm8450-liuqin/include/asm-generic/signal.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/signal.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/signal-defs.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/siginfo.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/siginfo.h \
  /root/linux-sm8450-liuqin/include/linux/spinlock.h \
  /root/linux-sm8450-liuqin/include/linux/bottom_half.h \
  /root/linux-sm8450-liuqin/include/linux/lockdep.h \
    $(wildcard include/config/DEBUG_LOCKING_API_SELFTESTS) \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/mmiowb.h \
  /root/linux-sm8450-liuqin/include/asm-generic/mmiowb.h \
    $(wildcard include/config/MMIOWB) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/spinlock.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/qspinlock.h \
  /root/linux-sm8450-liuqin/include/asm-generic/qspinlock.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/qrwlock.h \
  /root/linux-sm8450-liuqin/include/asm-generic/qrwlock.h \
  /root/linux-sm8450-liuqin/include/linux/rwlock.h \
  /root/linux-sm8450-liuqin/include/linux/spinlock_api_smp.h \
    $(wildcard include/config/INLINE_SPIN_LOCK) \
    $(wildcard include/config/INLINE_SPIN_LOCK_BH) \
    $(wildcard include/config/INLINE_SPIN_LOCK_IRQ) \
    $(wildcard include/config/INLINE_SPIN_LOCK_IRQSAVE) \
    $(wildcard include/config/INLINE_SPIN_TRYLOCK) \
    $(wildcard include/config/INLINE_SPIN_TRYLOCK_BH) \
    $(wildcard include/config/UNINLINE_SPIN_UNLOCK) \
    $(wildcard include/config/INLINE_SPIN_UNLOCK_BH) \
    $(wildcard include/config/INLINE_SPIN_UNLOCK_IRQ) \
    $(wildcard include/config/INLINE_SPIN_UNLOCK_IRQRESTORE) \
    $(wildcard include/config/GENERIC_LOCKBREAK) \
  /root/linux-sm8450-liuqin/include/linux/rwlock_api_smp.h \
    $(wildcard include/config/INLINE_READ_LOCK) \
    $(wildcard include/config/INLINE_WRITE_LOCK) \
    $(wildcard include/config/INLINE_READ_LOCK_BH) \
    $(wildcard include/config/INLINE_WRITE_LOCK_BH) \
    $(wildcard include/config/INLINE_READ_LOCK_IRQ) \
    $(wildcard include/config/INLINE_WRITE_LOCK_IRQ) \
    $(wildcard include/config/INLINE_READ_LOCK_IRQSAVE) \
    $(wildcard include/config/INLINE_WRITE_LOCK_IRQSAVE) \
    $(wildcard include/config/INLINE_READ_TRYLOCK) \
    $(wildcard include/config/INLINE_WRITE_TRYLOCK) \
    $(wildcard include/config/INLINE_READ_UNLOCK) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK) \
    $(wildcard include/config/INLINE_READ_UNLOCK_BH) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK_BH) \
    $(wildcard include/config/INLINE_READ_UNLOCK_IRQ) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK_IRQ) \
    $(wildcard include/config/INLINE_READ_UNLOCK_IRQRESTORE) \
    $(wildcard include/config/INLINE_WRITE_UNLOCK_IRQRESTORE) \
  /root/linux-sm8450-liuqin/include/linux/syscall_user_dispatch_types.h \
  /root/linux-sm8450-liuqin/include/linux/mm_types_task.h \
    $(wildcard include/config/ARCH_WANT_BATCHED_UNMAP_TLB_FLUSH) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/tlbbatch.h \
  /root/linux-sm8450-liuqin/include/linux/netdevice_xmit.h \
    $(wildcard include/config/NET_EGRESS) \
    $(wildcard include/config/NET_ACT_MIRRED) \
    $(wildcard include/config/NF_DUP_NETDEV) \
  /root/linux-sm8450-liuqin/include/linux/task_io_accounting.h \
    $(wildcard include/config/TASK_IO_ACCOUNTING) \
  /root/linux-sm8450-liuqin/include/linux/posix-timers_types.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/rseq.h \
  /root/linux-sm8450-liuqin/include/linux/seqlock_types.h \
  /root/linux-sm8450-liuqin/include/linux/kcsan.h \
  /root/linux-sm8450-liuqin/include/linux/rv.h \
    $(wildcard include/config/RV_LTL_MONITOR) \
    $(wildcard include/config/RV_REACTORS) \
  /root/linux-sm8450-liuqin/include/linux/uidgid_types.h \
  /root/linux-sm8450-liuqin/include/linux/tracepoint-defs.h \
  /root/linux-sm8450-liuqin/include/linux/unwind_deferred_types.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/kmap_size.h \
  /root/linux-sm8450-liuqin/include/asm-generic/kmap_size.h \
    $(wildcard include/config/DEBUG_KMAP_LOCAL) \
  /root/linux-sm8450-liuqin/include/linux/sched/ext.h \
    $(wildcard include/config/EXT_GROUP_SCHED) \
  /root/linux-sm8450-liuqin/include/clocksource/arm_arch_timer.h \
    $(wildcard include/config/ARM_ARCH_TIMER) \
  /root/linux-sm8450-liuqin/include/linux/timecounter.h \
  /root/linux-sm8450-liuqin/include/asm-generic/timex.h \
  /root/linux-sm8450-liuqin/include/vdso/time32.h \
  /root/linux-sm8450-liuqin/include/vdso/time.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/compat.h \
  /root/linux-sm8450-liuqin/include/asm-generic/compat.h \
    $(wildcard include/config/COMPAT_FOR_U64_ALIGNMENT) \
  /root/linux-sm8450-liuqin/include/linux/sched/task_stack.h \
    $(wildcard include/config/STACK_GROWSUP) \
    $(wildcard include/config/DEBUG_STACK_USAGE) \
  /root/linux-sm8450-liuqin/include/uapi/linux/magic.h \
  /root/linux-sm8450-liuqin/include/linux/refcount.h \
  /root/linux-sm8450-liuqin/include/linux/kasan.h \
    $(wildcard include/config/KASAN_STACK) \
    $(wildcard include/config/KASAN_VMALLOC) \
  /root/linux-sm8450-liuqin/include/uapi/linux/stat.h \
  /root/linux-sm8450-liuqin/include/linux/uidgid.h \
    $(wildcard include/config/MULTIUSER) \
    $(wildcard include/config/USER_NS) \
  /root/linux-sm8450-liuqin/include/linux/highuid.h \
  /root/linux-sm8450-liuqin/include/linux/buildid.h \
    $(wildcard include/config/VMCORE_INFO) \
  /root/linux-sm8450-liuqin/include/linux/kmod.h \
  /root/linux-sm8450-liuqin/include/linux/umh.h \
  /root/linux-sm8450-liuqin/include/linux/gfp.h \
    $(wildcard include/config/ZONE_DMA) \
    $(wildcard include/config/ZONE_DMA32) \
    $(wildcard include/config/ZONE_DEVICE) \
    $(wildcard include/config/CONTIG_ALLOC) \
  /root/linux-sm8450-liuqin/include/linux/mmzone.h \
    $(wildcard include/config/ARCH_FORCE_MAX_ORDER) \
    $(wildcard include/config/PAGE_BLOCK_MAX_ORDER) \
    $(wildcard include/config/CMA) \
    $(wildcard include/config/MEMORY_ISOLATION) \
    $(wildcard include/config/ZSMALLOC) \
    $(wildcard include/config/UNACCEPTED_MEMORY) \
    $(wildcard include/config/IOMMU_SUPPORT) \
    $(wildcard include/config/SWAP) \
    $(wildcard include/config/HUGETLB_PAGE) \
    $(wildcard include/config/TRANSPARENT_HUGEPAGE) \
    $(wildcard include/config/LRU_GEN_STATS) \
    $(wildcard include/config/LRU_GEN_WALKS_MMU) \
    $(wildcard include/config/MEMORY_FAILURE) \
    $(wildcard include/config/PAGE_EXTENSION) \
    $(wildcard include/config/DEFERRED_STRUCT_PAGE_INIT) \
    $(wildcard include/config/HAVE_MEMORYLESS_NODES) \
    $(wildcard include/config/SPARSEMEM_EXTREME) \
    $(wildcard include/config/SPARSEMEM_VMEMMAP_PREINIT) \
    $(wildcard include/config/HAVE_ARCH_PFN_VALID) \
  /root/linux-sm8450-liuqin/include/linux/list_nulls.h \
  /root/linux-sm8450-liuqin/include/linux/wait.h \
  /root/linux-sm8450-liuqin/include/linux/seqlock.h \
  /root/linux-sm8450-liuqin/include/linux/mutex.h \
  /root/linux-sm8450-liuqin/include/linux/debug_locks.h \
  /root/linux-sm8450-liuqin/include/linux/pageblock-flags.h \
    $(wildcard include/config/HUGETLB_PAGE_SIZE_VARIABLE) \
  /root/linux-sm8450-liuqin/include/linux/page-flags-layout.h \
  /root/linux-sm8450-liuqin/include/generated/bounds.h \
  /root/linux-sm8450-liuqin/include/linux/mm_types.h \
    $(wildcard include/config/HAVE_ALIGNED_STRUCT_PAGE) \
    $(wildcard include/config/HUGETLB_PMD_PAGE_TABLE_SHARING) \
    $(wildcard include/config/SLAB_FREELIST_HARDENED) \
    $(wildcard include/config/USERFAULTFD) \
    $(wildcard include/config/ANON_VMA_NAME) \
    $(wildcard include/config/PER_VMA_LOCK) \
    $(wildcard include/config/HAVE_ARCH_COMPAT_MMAP_BASES) \
    $(wildcard include/config/MEMBARRIER) \
    $(wildcard include/config/FUTEX_PRIVATE_HASH) \
    $(wildcard include/config/AIO) \
    $(wildcard include/config/MMU_NOTIFIER) \
    $(wildcard include/config/SPLIT_PMD_PTLOCKS) \
    $(wildcard include/config/IOMMU_MM_DATA) \
    $(wildcard include/config/KSM) \
    $(wildcard include/config/MM_ID) \
    $(wildcard include/config/CORE_DUMP_DEFAULT_ELF_HEADERS) \
  /root/linux-sm8450-liuqin/include/linux/auxvec.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/auxvec.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/auxvec.h \
  /root/linux-sm8450-liuqin/include/linux/kref.h \
  /root/linux-sm8450-liuqin/include/linux/rbtree.h \
  /root/linux-sm8450-liuqin/include/linux/rcupdate.h \
    $(wildcard include/config/TINY_RCU) \
    $(wildcard include/config/RCU_STRICT_GRACE_PERIOD) \
    $(wildcard include/config/RCU_LAZY) \
    $(wildcard include/config/RCU_STALL_COMMON) \
    $(wildcard include/config/KVM_XFER_TO_GUEST_WORK) \
    $(wildcard include/config/RCU_NOCB_CPU) \
    $(wildcard include/config/TASKS_RCU_GENERIC) \
    $(wildcard include/config/TASKS_RUDE_RCU) \
    $(wildcard include/config/TREE_RCU) \
    $(wildcard include/config/DEBUG_OBJECTS_RCU_HEAD) \
    $(wildcard include/config/PROVE_RCU) \
    $(wildcard include/config/ARCH_WEAK_RELEASE_ACQUIRE) \
  /root/linux-sm8450-liuqin/include/linux/context_tracking_irq.h \
    $(wildcard include/config/CONTEXT_TRACKING_IDLE) \
  /root/linux-sm8450-liuqin/include/linux/rcutree.h \
  /root/linux-sm8450-liuqin/include/linux/maple_tree.h \
    $(wildcard include/config/MAPLE_RCU_DISABLED) \
    $(wildcard include/config/DEBUG_MAPLE_TREE) \
  /root/linux-sm8450-liuqin/include/linux/rwsem.h \
    $(wildcard include/config/RWSEM_SPIN_ON_OWNER) \
    $(wildcard include/config/DEBUG_RWSEMS) \
  /root/linux-sm8450-liuqin/include/linux/completion.h \
  /root/linux-sm8450-liuqin/include/linux/swait.h \
  /root/linux-sm8450-liuqin/include/linux/uprobes.h \
  /root/linux-sm8450-liuqin/include/linux/timer.h \
    $(wildcard include/config/DEBUG_OBJECTS_TIMERS) \
  /root/linux-sm8450-liuqin/include/linux/ktime.h \
  /root/linux-sm8450-liuqin/include/linux/jiffies.h \
  /root/linux-sm8450-liuqin/include/vdso/jiffies.h \
  /root/linux-sm8450-liuqin/include/generated/timeconst.h \
  /root/linux-sm8450-liuqin/include/vdso/ktime.h \
  /root/linux-sm8450-liuqin/include/linux/timekeeping.h \
    $(wildcard include/config/POSIX_AUX_CLOCKS) \
    $(wildcard include/config/GENERIC_CMOS_UPDATE) \
  /root/linux-sm8450-liuqin/include/linux/clocksource_ids.h \
  /root/linux-sm8450-liuqin/include/linux/debugobjects.h \
    $(wildcard include/config/DEBUG_OBJECTS) \
    $(wildcard include/config/DEBUG_OBJECTS_FREE) \
  /root/linux-sm8450-liuqin/include/linux/workqueue.h \
    $(wildcard include/config/DEBUG_OBJECTS_WORK) \
    $(wildcard include/config/FREEZER) \
    $(wildcard include/config/WQ_WATCHDOG) \
  /root/linux-sm8450-liuqin/include/linux/workqueue_types.h \
  /root/linux-sm8450-liuqin/include/linux/percpu_counter.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/mmu.h \
    $(wildcard include/config/ARM64_E0PD) \
  /root/linux-sm8450-liuqin/include/linux/page-flags.h \
    $(wildcard include/config/PAGE_IDLE_FLAG) \
    $(wildcard include/config/ARCH_USES_PG_ARCH_2) \
    $(wildcard include/config/ARCH_USES_PG_ARCH_3) \
    $(wildcard include/config/MIGRATION) \
    $(wildcard include/config/HUGETLB_PAGE_OPTIMIZE_VMEMMAP) \
    $(wildcard include/config/DEBUG_KMAP_LOCAL_FORCE_MAP) \
  /root/linux-sm8450-liuqin/include/linux/local_lock.h \
  /root/linux-sm8450-liuqin/include/linux/local_lock_internal.h \
  /root/linux-sm8450-liuqin/include/linux/zswap.h \
    $(wildcard include/config/ZSWAP) \
  /root/linux-sm8450-liuqin/include/linux/memory_hotplug.h \
    $(wildcard include/config/ARCH_HAS_ADD_PAGES) \
    $(wildcard include/config/MEMORY_HOTREMOVE) \
  /root/linux-sm8450-liuqin/include/linux/notifier.h \
  /root/linux-sm8450-liuqin/include/linux/srcu.h \
    $(wildcard include/config/TINY_SRCU) \
    $(wildcard include/config/NEED_SRCU_NMI_SAFE) \
  /root/linux-sm8450-liuqin/include/linux/rcu_segcblist.h \
  /root/linux-sm8450-liuqin/include/linux/srcutree.h \
  /root/linux-sm8450-liuqin/include/linux/rcu_node_tree.h \
    $(wildcard include/config/RCU_FANOUT) \
    $(wildcard include/config/RCU_FANOUT_LEAF) \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/mmzone.h \
  /root/linux-sm8450-liuqin/include/asm-generic/mmzone.h \
  /root/linux-sm8450-liuqin/include/linux/topology.h \
    $(wildcard include/config/USE_PERCPU_NUMA_NODE_ID) \
    $(wildcard include/config/SCHED_SMT) \
    $(wildcard include/config/GENERIC_ARCH_TOPOLOGY) \
  /root/linux-sm8450-liuqin/include/linux/arch_topology.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/topology.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/numa.h \
  /root/linux-sm8450-liuqin/include/asm-generic/numa.h \
    $(wildcard include/config/NUMA_EMU) \
  /root/linux-sm8450-liuqin/include/asm-generic/topology.h \
  /root/linux-sm8450-liuqin/include/linux/sysctl.h \
    $(wildcard include/config/SYSCTL) \
  /root/linux-sm8450-liuqin/include/uapi/linux/sysctl.h \
  /root/linux-sm8450-liuqin/include/linux/elf.h \
    $(wildcard include/config/ARCH_HAVE_EXTRA_ELF_NOTES) \
    $(wildcard include/config/ARCH_USE_GNU_PROPERTY) \
    $(wildcard include/config/ARCH_HAVE_ELF_PROT) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/elf.h \
    $(wildcard include/config/COMPAT_VDSO) \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/user.h \
  /root/linux-sm8450-liuqin/include/asm-generic/user.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/elf.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/elf-em.h \
  /root/linux-sm8450-liuqin/include/linux/fs.h \
    $(wildcard include/config/FANOTIFY_ACCESS_PERMISSIONS) \
    $(wildcard include/config/READ_ONLY_THP_FOR_FS) \
    $(wildcard include/config/FS_POSIX_ACL) \
    $(wildcard include/config/CGROUP_WRITEBACK) \
    $(wildcard include/config/IMA) \
    $(wildcard include/config/FILE_LOCKING) \
    $(wildcard include/config/FSNOTIFY) \
    $(wildcard include/config/FS_ENCRYPTION) \
    $(wildcard include/config/FS_VERITY) \
    $(wildcard include/config/EPOLL) \
    $(wildcard include/config/UNICODE) \
    $(wildcard include/config/QUOTA) \
    $(wildcard include/config/FS_DAX) \
    $(wildcard include/config/BLOCK) \
  /root/linux-sm8450-liuqin/include/linux/vfsdebug.h \
    $(wildcard include/config/DEBUG_VFS) \
  /root/linux-sm8450-liuqin/include/linux/wait_bit.h \
  /root/linux-sm8450-liuqin/include/linux/kdev_t.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/kdev_t.h \
  /root/linux-sm8450-liuqin/include/linux/dcache.h \
  /root/linux-sm8450-liuqin/include/linux/rculist.h \
    $(wildcard include/config/PROVE_RCU_LIST) \
  /root/linux-sm8450-liuqin/include/linux/rculist_bl.h \
  /root/linux-sm8450-liuqin/include/linux/list_bl.h \
  /root/linux-sm8450-liuqin/include/linux/bit_spinlock.h \
  /root/linux-sm8450-liuqin/include/linux/lockref.h \
    $(wildcard include/config/ARCH_USE_CMPXCHG_LOCKREF) \
  /root/linux-sm8450-liuqin/include/linux/stringhash.h \
    $(wildcard include/config/DCACHE_WORD_ACCESS) \
  /root/linux-sm8450-liuqin/include/linux/hash.h \
    $(wildcard include/config/HAVE_ARCH_HASH) \
  /root/linux-sm8450-liuqin/include/linux/path.h \
  /root/linux-sm8450-liuqin/include/linux/list_lru.h \
  /root/linux-sm8450-liuqin/include/linux/shrinker.h \
    $(wildcard include/config/SHRINKER_DEBUG) \
  /root/linux-sm8450-liuqin/include/linux/xarray.h \
    $(wildcard include/config/XARRAY_MULTI) \
  /root/linux-sm8450-liuqin/include/linux/sched/mm.h \
    $(wildcard include/config/MMU_LAZY_TLB_REFCOUNT) \
    $(wildcard include/config/ARCH_HAS_MEMBARRIER_CALLBACKS) \
    $(wildcard include/config/ARCH_HAS_SYNC_CORE_BEFORE_USERMODE) \
  /root/linux-sm8450-liuqin/include/linux/sync_core.h \
    $(wildcard include/config/ARCH_HAS_PREPARE_SYNC_CORE_CMD) \
  /root/linux-sm8450-liuqin/include/linux/sched/coredump.h \
  /root/linux-sm8450-liuqin/include/linux/radix-tree.h \
  /root/linux-sm8450-liuqin/include/linux/pid.h \
  /root/linux-sm8450-liuqin/include/linux/capability.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/capability.h \
  /root/linux-sm8450-liuqin/include/linux/semaphore.h \
  /root/linux-sm8450-liuqin/include/linux/fcntl.h \
    $(wildcard include/config/ARCH_32BIT_OFF_T) \
  /root/linux-sm8450-liuqin/include/uapi/linux/fcntl.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/uapi/asm/fcntl.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/fcntl.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/openat2.h \
  /root/linux-sm8450-liuqin/include/linux/migrate_mode.h \
  /root/linux-sm8450-liuqin/include/linux/percpu-rwsem.h \
  /root/linux-sm8450-liuqin/include/linux/rcuwait.h \
  /root/linux-sm8450-liuqin/include/linux/sched/signal.h \
    $(wildcard include/config/SCHED_AUTOGROUP) \
    $(wildcard include/config/BSD_PROCESS_ACCT) \
    $(wildcard include/config/TASKSTATS) \
  /root/linux-sm8450-liuqin/include/linux/signal.h \
    $(wildcard include/config/DYNAMIC_SIGFRAME) \
    $(wildcard include/config/PROC_FS) \
  /root/linux-sm8450-liuqin/include/linux/sched/jobctl.h \
  /root/linux-sm8450-liuqin/include/linux/sched/task.h \
    $(wildcard include/config/HAVE_EXIT_THREAD) \
    $(wildcard include/config/ARCH_WANTS_DYNAMIC_TASK_STRUCT) \
    $(wildcard include/config/HAVE_ARCH_THREAD_STRUCT_WHITELIST) \
  /root/linux-sm8450-liuqin/include/linux/uaccess.h \
    $(wildcard include/config/ARCH_HAS_SUBPAGE_FAULTS) \
    $(wildcard include/config/HARDENED_USERCOPY) \
  /root/linux-sm8450-liuqin/include/linux/fault-inject-usercopy.h \
    $(wildcard include/config/FAULT_INJECTION_USERCOPY) \
  /root/linux-sm8450-liuqin/include/linux/nospec.h \
  /root/linux-sm8450-liuqin/include/linux/ucopysize.h \
    $(wildcard include/config/HARDENED_USERCOPY_DEFAULT_ON) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/uaccess.h \
    $(wildcard include/config/CC_HAS_ASM_GOTO_OUTPUT) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/kernel-pgtable.h \
    $(wildcard include/config/RELOCATABLE) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/asm-extable.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/mte.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/extable.h \
    $(wildcard include/config/BPF_JIT) \
  /root/linux-sm8450-liuqin/include/asm-generic/access_ok.h \
    $(wildcard include/config/ALTERNATE_USER_ADDRESS_SPACE) \
  /root/linux-sm8450-liuqin/include/linux/cred.h \
  /root/linux-sm8450-liuqin/include/linux/key.h \
    $(wildcard include/config/KEY_NOTIFICATIONS) \
    $(wildcard include/config/NET) \
  /root/linux-sm8450-liuqin/include/linux/assoc_array.h \
    $(wildcard include/config/ASSOCIATIVE_ARRAY) \
  /root/linux-sm8450-liuqin/include/linux/sched/user.h \
    $(wildcard include/config/VFIO_PCI_ZDEV_KVM) \
    $(wildcard include/config/IOMMUFD) \
    $(wildcard include/config/WATCH_QUEUE) \
  /root/linux-sm8450-liuqin/include/linux/ratelimit.h \
  /root/linux-sm8450-liuqin/include/linux/posix-timers.h \
  /root/linux-sm8450-liuqin/include/linux/alarmtimer.h \
    $(wildcard include/config/RTC_CLASS) \
  /root/linux-sm8450-liuqin/include/linux/hrtimer.h \
    $(wildcard include/config/HIGH_RES_TIMERS) \
    $(wildcard include/config/TIME_LOW_RES) \
    $(wildcard include/config/TIMERFD) \
  /root/linux-sm8450-liuqin/include/linux/hrtimer_defs.h \
  /root/linux-sm8450-liuqin/include/linux/timerqueue.h \
  /root/linux-sm8450-liuqin/include/linux/rcuref.h \
  /root/linux-sm8450-liuqin/include/linux/rcu_sync.h \
  /root/linux-sm8450-liuqin/include/linux/delayed_call.h \
  /root/linux-sm8450-liuqin/include/linux/errseq.h \
  /root/linux-sm8450-liuqin/include/linux/ioprio.h \
  /root/linux-sm8450-liuqin/include/linux/sched/rt.h \
  /root/linux-sm8450-liuqin/include/linux/iocontext.h \
    $(wildcard include/config/BLK_ICQ) \
  /root/linux-sm8450-liuqin/include/uapi/linux/ioprio.h \
  /root/linux-sm8450-liuqin/include/linux/fs_types.h \
  /root/linux-sm8450-liuqin/include/linux/mount.h \
  /root/linux-sm8450-liuqin/include/linux/mnt_idmapping.h \
  /root/linux-sm8450-liuqin/include/linux/slab.h \
    $(wildcard include/config/FAILSLAB) \
    $(wildcard include/config/KFENCE) \
    $(wildcard include/config/SLUB_TINY) \
    $(wildcard include/config/SLUB_DEBUG) \
    $(wildcard include/config/SLAB_BUCKETS) \
    $(wildcard include/config/KVFREE_RCU_BATCHED) \
  /root/linux-sm8450-liuqin/include/linux/percpu-refcount.h \
  /root/linux-sm8450-liuqin/include/linux/rw_hint.h \
  /root/linux-sm8450-liuqin/include/linux/file_ref.h \
  /root/linux-sm8450-liuqin/include/linux/unicode.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/fs.h \
  /root/linux-sm8450-liuqin/include/linux/quota.h \
    $(wildcard include/config/QUOTA_NETLINK_INTERFACE) \
  /root/linux-sm8450-liuqin/include/uapi/linux/dqblk_xfs.h \
  /root/linux-sm8450-liuqin/include/linux/dqblk_v1.h \
  /root/linux-sm8450-liuqin/include/linux/dqblk_v2.h \
  /root/linux-sm8450-liuqin/include/linux/dqblk_qtree.h \
  /root/linux-sm8450-liuqin/include/linux/projid.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/quota.h \
  /root/linux-sm8450-liuqin/include/linux/kobject.h \
    $(wildcard include/config/UEVENT_HELPER) \
    $(wildcard include/config/DEBUG_KOBJECT_RELEASE) \
  /root/linux-sm8450-liuqin/include/linux/sysfs.h \
  /root/linux-sm8450-liuqin/include/linux/kernfs.h \
    $(wildcard include/config/KERNFS) \
  /root/linux-sm8450-liuqin/include/linux/idr.h \
  /root/linux-sm8450-liuqin/include/linux/kobject_ns.h \
  /root/linux-sm8450-liuqin/include/linux/moduleparam.h \
    $(wildcard include/config/ALPHA) \
    $(wildcard include/config/PPC64) \
  /root/linux-sm8450-liuqin/include/linux/rbtree_latch.h \
  /root/linux-sm8450-liuqin/include/linux/error-injection.h \
  /root/linux-sm8450-liuqin/include/asm-generic/error-injection.h \
  /root/linux-sm8450-liuqin/include/linux/dynamic_debug.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/module.h \
  /root/linux-sm8450-liuqin/include/asm-generic/module.h \
    $(wildcard include/config/HAVE_MOD_ARCH_SPECIFIC) \
  /root/linux-sm8450-liuqin/include/linux/debugfs.h \
    $(wildcard include/config/DEBUG_FS) \
  /root/linux-sm8450-liuqin/include/linux/seq_file.h \
  /root/linux-sm8450-liuqin/include/linux/string_helpers.h \
  /root/linux-sm8450-liuqin/include/linux/ctype.h \
  /root/linux-sm8450-liuqin/include/linux/string_choices.h \
  /root/linux-sm8450-liuqin/include/linux/spi/spi.h \
    $(wildcard include/config/SPI_SLAVE) \
    $(wildcard include/config/ACPI) \
    $(wildcard include/config/SPI_MASTER) \
    $(wildcard include/config/SPI) \
  /root/linux-sm8450-liuqin/include/linux/acpi.h \
    $(wildcard include/config/ACPI_TABLE_LIB) \
    $(wildcard include/config/ACPI_DEBUGGER) \
    $(wildcard include/config/X86) \
    $(wildcard include/config/LOONGARCH) \
    $(wildcard include/config/RISCV) \
    $(wildcard include/config/ACPI_PROCESSOR_CSTATE) \
    $(wildcard include/config/ACPI_HOTPLUG_CPU) \
    $(wildcard include/config/ACPI_HOTPLUG_IOAPIC) \
    $(wildcard include/config/X86_IO_APIC) \
    $(wildcard include/config/PCI) \
    $(wildcard include/config/ACPI_WMI) \
    $(wildcard include/config/ACPI_THERMAL_LIB) \
    $(wildcard include/config/ACPI_HMAT) \
    $(wildcard include/config/ACPI_NUMA) \
    $(wildcard include/config/HIBERNATION) \
    $(wildcard include/config/PM_SLEEP) \
    $(wildcard include/config/ACPI_HOTPLUG_MEMORY) \
    $(wildcard include/config/ACPI_CONTAINER) \
    $(wildcard include/config/ACPI_GTDT) \
    $(wildcard include/config/ACPI_MRRM) \
    $(wildcard include/config/SUSPEND) \
    $(wildcard include/config/PM) \
    $(wildcard include/config/ACPI_EC) \
    $(wildcard include/config/GPIOLIB) \
    $(wildcard include/config/ACPI_TABLE_UPGRADE) \
    $(wildcard include/config/ACPI_WATCHDOG) \
    $(wildcard include/config/ACPI_SPCR_TABLE) \
    $(wildcard include/config/ACPI_GENERIC_GSI) \
    $(wildcard include/config/ACPI_LPIT) \
    $(wildcard include/config/ACPI_PROCESSOR_IDLE) \
    $(wildcard include/config/ACPI_PPTT) \
    $(wildcard include/config/ACPI_PCC) \
    $(wildcard include/config/ACPI_FFH) \
  /root/linux-sm8450-liuqin/include/linux/ioport.h \
  /root/linux-sm8450-liuqin/include/linux/resource_ext.h \
  /root/linux-sm8450-liuqin/include/linux/device.h \
    $(wildcard include/config/GENERIC_MSI_IRQ) \
    $(wildcard include/config/ENERGY_MODEL) \
    $(wildcard include/config/PINCTRL) \
    $(wildcard include/config/ARCH_HAS_DMA_OPS) \
    $(wildcard include/config/DMA_DECLARE_COHERENT) \
    $(wildcard include/config/DMA_CMA) \
    $(wildcard include/config/SWIOTLB) \
    $(wildcard include/config/SWIOTLB_DYNAMIC) \
    $(wildcard include/config/ARCH_HAS_SYNC_DMA_FOR_DEVICE) \
    $(wildcard include/config/ARCH_HAS_SYNC_DMA_FOR_CPU) \
    $(wildcard include/config/ARCH_HAS_SYNC_DMA_FOR_CPU_ALL) \
    $(wildcard include/config/DMA_OPS_BYPASS) \
    $(wildcard include/config/DMA_NEED_SYNC) \
    $(wildcard include/config/IOMMU_DMA) \
    $(wildcard include/config/OF) \
    $(wildcard include/config/DEVTMPFS) \
  /root/linux-sm8450-liuqin/include/linux/dev_printk.h \
  /root/linux-sm8450-liuqin/include/linux/energy_model.h \
  /root/linux-sm8450-liuqin/include/linux/sched/cpufreq.h \
    $(wildcard include/config/CPU_FREQ) \
  /root/linux-sm8450-liuqin/include/linux/sched/topology.h \
    $(wildcard include/config/SCHED_CLUSTER) \
    $(wildcard include/config/SCHED_MC) \
    $(wildcard include/config/CPU_FREQ_GOV_SCHEDUTIL) \
  /root/linux-sm8450-liuqin/include/linux/sched/idle.h \
  /root/linux-sm8450-liuqin/include/linux/sched/sd_flags.h \
  /root/linux-sm8450-liuqin/include/linux/klist.h \
  /root/linux-sm8450-liuqin/include/linux/pm.h \
    $(wildcard include/config/VT_CONSOLE_SLEEP) \
    $(wildcard include/config/CXL_SUSPEND) \
    $(wildcard include/config/PM_CLK) \
    $(wildcard include/config/PM_GENERIC_DOMAINS) \
  /root/linux-sm8450-liuqin/include/linux/device/bus.h \
  /root/linux-sm8450-liuqin/include/linux/device/class.h \
  /root/linux-sm8450-liuqin/include/linux/device/devres.h \
    $(wildcard include/config/HAS_IOMEM) \
  /root/linux-sm8450-liuqin/include/linux/device/driver.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/device.h \
  /root/linux-sm8450-liuqin/include/linux/pm_wakeup.h \
  /root/linux-sm8450-liuqin/include/linux/mod_devicetable.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/mei.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/mei_uuid.h \
  /root/linux-sm8450-liuqin/include/linux/property.h \
  /root/linux-sm8450-liuqin/include/linux/fwnode.h \
  /root/linux-sm8450-liuqin/include/linux/node.h \
    $(wildcard include/config/HMEM_REPORTING) \
  /root/linux-sm8450-liuqin/include/acpi/acpi.h \
  /root/linux-sm8450-liuqin/include/acpi/platform/acenv.h \
  /root/linux-sm8450-liuqin/include/acpi/platform/acgcc.h \
  /root/linux-sm8450-liuqin/include/acpi/platform/aclinux.h \
    $(wildcard include/config/ACPI_REDUCED_HARDWARE_ONLY) \
    $(wildcard include/config/ACPI_DEBUG) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/acenv.h \
  /root/linux-sm8450-liuqin/include/acpi/acnames.h \
  /root/linux-sm8450-liuqin/include/acpi/actypes.h \
  /root/linux-sm8450-liuqin/include/acpi/acexcep.h \
  /root/linux-sm8450-liuqin/include/acpi/actbl.h \
  /root/linux-sm8450-liuqin/include/acpi/actbl1.h \
  /root/linux-sm8450-liuqin/include/acpi/actbl2.h \
  /root/linux-sm8450-liuqin/include/acpi/actbl3.h \
  /root/linux-sm8450-liuqin/include/acpi/acrestyp.h \
  /root/linux-sm8450-liuqin/include/acpi/platform/acenvex.h \
  /root/linux-sm8450-liuqin/include/acpi/platform/aclinuxex.h \
  /root/linux-sm8450-liuqin/include/acpi/platform/acgccex.h \
  /root/linux-sm8450-liuqin/include/acpi/acoutput.h \
  /root/linux-sm8450-liuqin/include/acpi/acpiosxf.h \
  /root/linux-sm8450-liuqin/include/acpi/acpixf.h \
  /root/linux-sm8450-liuqin/include/acpi/acconfig.h \
  /root/linux-sm8450-liuqin/include/acpi/acbuffer.h \
  /root/linux-sm8450-liuqin/include/acpi/acpi_numa.h \
  /root/linux-sm8450-liuqin/include/linux/fw_table.h \
    $(wildcard include/config/CXL_BUS) \
  /root/linux-sm8450-liuqin/include/acpi/acpi_bus.h \
    $(wildcard include/config/X86_ANDROID_TABLETS) \
    $(wildcard include/config/ACPI_SYSTEM_POWER_STATES_SUPPORT) \
    $(wildcard include/config/ACPI_SLEEP) \
  /root/linux-sm8450-liuqin/include/acpi/acpi_drivers.h \
    $(wildcard include/config/ACPI_DOCK) \
  /root/linux-sm8450-liuqin/include/acpi/acpi_io.h \
  /root/linux-sm8450-liuqin/include/linux/io.h \
    $(wildcard include/config/HAS_IOPORT_MAP) \
    $(wildcard include/config/STRICT_DEVMEM) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/io.h \
  /root/linux-sm8450-liuqin/include/linux/pgtable.h \
    $(wildcard include/config/HIGHPTE) \
    $(wildcard include/config/ARCH_HAS_NONLEAF_PMD_YOUNG) \
    $(wildcard include/config/ARCH_HAS_HW_PTE_YOUNG) \
    $(wildcard include/config/GUP_GET_PXX_LOW_HIGH) \
    $(wildcard include/config/ARCH_WANT_PMD_MKWRITE) \
    $(wildcard include/config/HAVE_ARCH_TRANSPARENT_HUGEPAGE_PUD) \
    $(wildcard include/config/HAVE_ARCH_SOFT_DIRTY) \
    $(wildcard include/config/ARCH_ENABLE_THP_MIGRATION) \
    $(wildcard include/config/HAVE_ARCH_HUGE_VMAP) \
    $(wildcard include/config/X86_ESPFIX64) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/pgtable.h \
    $(wildcard include/config/DEBUG_PAGEALLOC) \
    $(wildcard include/config/ARCH_SUPPORTS_PMD_PFNMAP) \
    $(wildcard include/config/PAGE_TABLE_CHECK) \
    $(wildcard include/config/ARM64_CONTPTE) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/proc-fns.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/tlbflush.h \
  /root/linux-sm8450-liuqin/include/linux/mmu_notifier.h \
  /root/linux-sm8450-liuqin/include/linux/mmap_lock.h \
  /root/linux-sm8450-liuqin/include/linux/interval_tree.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/fixmap.h \
    $(wildcard include/config/ACPI_APEI_GHES) \
    $(wildcard include/config/ARM_SDE_INTERFACE) \
  /root/linux-sm8450-liuqin/include/asm-generic/fixmap.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/por.h \
  /root/linux-sm8450-liuqin/include/linux/page_table_check.h \
  /root/linux-sm8450-liuqin/include/asm-generic/pgtable_uffd.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/early_ioremap.h \
  /root/linux-sm8450-liuqin/include/asm-generic/early_ioremap.h \
    $(wildcard include/config/GENERIC_EARLY_IOREMAP) \
  /root/linux-sm8450-liuqin/include/asm-generic/io.h \
    $(wildcard include/config/GENERIC_IOMAP) \
    $(wildcard include/config/TRACE_MMIO_ACCESS) \
    $(wildcard include/config/HAS_IOPORT) \
    $(wildcard include/config/GENERIC_IOREMAP) \
  /root/linux-sm8450-liuqin/include/asm-generic/pci_iomap.h \
    $(wildcard include/config/NO_GENERIC_PCI_IOPORT_MAP) \
    $(wildcard include/config/GENERIC_PCI_IOMAP) \
  /root/linux-sm8450-liuqin/include/linux/logic_pio.h \
    $(wildcard include/config/INDIRECT_PIO) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/acpi.h \
    $(wildcard include/config/ACPI_APEI) \
  /root/linux-sm8450-liuqin/include/linux/cpuidle.h \
    $(wildcard include/config/ARCH_NEEDS_CPU_IDLE_COUPLED) \
    $(wildcard include/config/CPU_IDLE) \
    $(wildcard include/config/ARCH_HAS_CPU_RELAX) \
  /root/linux-sm8450-liuqin/include/linux/context_tracking.h \
    $(wildcard include/config/CONTEXT_TRACKING_USER) \
    $(wildcard include/config/HAVE_CONTEXT_TRACKING_USER_OFFSTACK) \
    $(wildcard include/config/CONTEXT_TRACKING_USER_FORCE) \
  /root/linux-sm8450-liuqin/include/linux/vtime.h \
    $(wildcard include/config/VIRT_CPU_ACCOUNTING) \
    $(wildcard include/config/IRQ_TIME_ACCOUNTING) \
  /root/linux-sm8450-liuqin/include/linux/context_tracking_state.h \
    $(wildcard include/config/CONTEXT_TRACKING) \
  /root/linux-sm8450-liuqin/include/linux/efi.h \
    $(wildcard include/config/X86_32) \
    $(wildcard include/config/EFI_ESRT) \
    $(wildcard include/config/EFI_SOFT_RESERVE) \
    $(wildcard include/config/EFI_CAPSULE_LOADER) \
    $(wildcard include/config/EFI_EMBEDDED_FIRMWARE) \
    $(wildcard include/config/LOAD_UEFI_KEYS) \
    $(wildcard include/config/XEN_EFI) \
  /root/linux-sm8450-liuqin/include/linux/proc_fs.h \
    $(wildcard include/config/PROC_PID_ARCH_STATUS) \
  /root/linux-sm8450-liuqin/include/linux/rtc.h \
    $(wildcard include/config/RTC_INTF_DEV_UIE_EMUL) \
    $(wildcard include/config/RTC_HCTOSYS_DEVICE) \
    $(wildcard include/config/RTC_NVMEM) \
    $(wildcard include/config/RTC_INTF_SYSFS) \
  /root/linux-sm8450-liuqin/include/linux/interrupt.h \
    $(wildcard include/config/IRQ_FORCED_THREADING) \
    $(wildcard include/config/GENERIC_IRQ_PROBE) \
    $(wildcard include/config/IRQ_TIMINGS) \
  /root/linux-sm8450-liuqin/include/linux/irqreturn.h \
  /root/linux-sm8450-liuqin/include/linux/hardirq.h \
  /root/linux-sm8450-liuqin/include/linux/ftrace_irq.h \
    $(wildcard include/config/HWLAT_TRACER) \
    $(wildcard include/config/OSNOISE_TRACER) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/hardirq.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/irq.h \
  /root/linux-sm8450-liuqin/include/asm-generic/irq.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/kvm_arm.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/esr.h \
  /root/linux-sm8450-liuqin/include/asm-generic/hardirq.h \
  /root/linux-sm8450-liuqin/include/linux/irq.h \
    $(wildcard include/config/GENERIC_IRQ_EFFECTIVE_AFF_MASK) \
    $(wildcard include/config/GENERIC_IRQ_IPI) \
    $(wildcard include/config/IRQ_DOMAIN_HIERARCHY) \
    $(wildcard include/config/DEPRECATED_IRQ_CPU_ONOFFLINE) \
    $(wildcard include/config/GENERIC_IRQ_MIGRATION) \
    $(wildcard include/config/GENERIC_PENDING_IRQ) \
    $(wildcard include/config/HARDIRQS_SW_RESEND) \
    $(wildcard include/config/GENERIC_IRQ_LEGACY) \
    $(wildcard include/config/GENERIC_IRQ_CHIP) \
    $(wildcard include/config/GENERIC_IRQ_MULTI_HANDLER) \
  /root/linux-sm8450-liuqin/include/linux/irqhandler.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/irq_regs.h \
  /root/linux-sm8450-liuqin/include/asm-generic/irq_regs.h \
  /root/linux-sm8450-liuqin/include/linux/irqdesc.h \
    $(wildcard include/config/GENERIC_IRQ_STAT_SNAPSHOT) \
    $(wildcard include/config/GENERIC_IRQ_DEBUGFS) \
    $(wildcard include/config/SPARSE_IRQ) \
    $(wildcard include/config/IRQ_DOMAIN) \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/hw_irq.h \
  /root/linux-sm8450-liuqin/include/asm-generic/hw_irq.h \
  /root/linux-sm8450-liuqin/include/linux/nvmem-provider.h \
    $(wildcard include/config/NVMEM) \
  /root/linux-sm8450-liuqin/include/linux/gpio/consumer.h \
    $(wildcard include/config/HTE) \
    $(wildcard include/config/GPIO_SYSFS) \
  /root/linux-sm8450-liuqin/include/uapi/linux/rtc.h \
  /root/linux-sm8450-liuqin/include/linux/cdev.h \
  /root/linux-sm8450-liuqin/include/linux/poll.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/poll.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/poll.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/poll.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/eventpoll.h \
  /root/linux-sm8450-liuqin/include/linux/pstore.h \
    $(wildcard include/config/ARM_THUMB) \
  /root/linux-sm8450-liuqin/include/linux/kmsg_dump.h \
  /root/linux-sm8450-liuqin/include/linux/range.h \
  /root/linux-sm8450-liuqin/include/linux/reboot.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/reboot.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/emergency-restart.h \
  /root/linux-sm8450-liuqin/include/asm-generic/emergency-restart.h \
  /root/linux-sm8450-liuqin/include/linux/memblock.h \
    $(wildcard include/config/ARCH_KEEP_MEMBLOCK) \
    $(wildcard include/config/HAVE_MEMBLOCK_PHYS_MAP) \
    $(wildcard include/config/MEMTEST) \
    $(wildcard include/config/MEMBLOCK_KHO_SCRATCH) \
  /root/linux-sm8450-liuqin/include/linux/mm.h \
    $(wildcard include/config/HAVE_ARCH_MMAP_RND_BITS) \
    $(wildcard include/config/HAVE_ARCH_MMAP_RND_COMPAT_BITS) \
    $(wildcard include/config/MEM_SOFT_DIRTY) \
    $(wildcard include/config/ARCH_USES_HIGH_VMA_FLAGS) \
    $(wildcard include/config/ARCH_HAS_PKEYS) \
    $(wildcard include/config/ARCH_PKEY_BITS) \
    $(wildcard include/config/X86_USER_SHADOW_STACK) \
    $(wildcard include/config/PARISC) \
    $(wildcard include/config/SPARC64) \
    $(wildcard include/config/HAVE_ARCH_USERFAULTFD_MINOR) \
    $(wildcard include/config/PPC32) \
    $(wildcard include/config/SHMEM) \
    $(wildcard include/config/ARCH_HAS_GIGANTIC_PAGE) \
    $(wildcard include/config/ARCH_HAS_PTE_SPECIAL) \
    $(wildcard include/config/ARCH_SUPPORTS_PUD_PFNMAP) \
    $(wildcard include/config/SPLIT_PTE_PTLOCKS) \
    $(wildcard include/config/DEBUG_VM_RB) \
    $(wildcard include/config/PAGE_POISONING) \
    $(wildcard include/config/INIT_ON_ALLOC_DEFAULT_ON) \
    $(wildcard include/config/INIT_ON_FREE_DEFAULT_ON) \
    $(wildcard include/config/ARCH_WANT_OPTIMIZE_DAX_VMEMMAP) \
    $(wildcard include/config/HUGETLBFS) \
    $(wildcard include/config/MAPPING_DIRTY_HELPERS) \
    $(wildcard include/config/MSEAL_SYSTEM_MAPPINGS) \
    $(wildcard include/config/PAGE_POOL) \
  /root/linux-sm8450-liuqin/include/linux/pgalloc_tag.h \
  /root/linux-sm8450-liuqin/include/linux/page_ext.h \
  /root/linux-sm8450-liuqin/include/linux/stacktrace.h \
    $(wildcard include/config/ARCH_STACKWALK) \
    $(wildcard include/config/STACKTRACE) \
    $(wildcard include/config/HAVE_RELIABLE_STACKTRACE) \
  /root/linux-sm8450-liuqin/include/linux/page_ref.h \
    $(wildcard include/config/DEBUG_PAGE_REF) \
  /root/linux-sm8450-liuqin/include/linux/memremap.h \
    $(wildcard include/config/DEVICE_PRIVATE) \
    $(wildcard include/config/PCI_P2PDMA) \
  /root/linux-sm8450-liuqin/include/linux/cacheinfo.h \
    $(wildcard include/config/ARCH_HAS_CPU_CACHE_ALIASING) \
  /root/linux-sm8450-liuqin/include/linux/cpuhplock.h \
  /root/linux-sm8450-liuqin/include/linux/huge_mm.h \
    $(wildcard include/config/PGTABLE_HAS_HUGE_LEAVES) \
  /root/linux-sm8450-liuqin/include/linux/vmstat.h \
    $(wildcard include/config/VM_EVENT_COUNTERS) \
    $(wildcard include/config/DEBUG_TLBFLUSH) \
    $(wildcard include/config/PER_VMA_LOCK_STATS) \
  /root/linux-sm8450-liuqin/include/linux/vm_event_item.h \
    $(wildcard include/config/MEMORY_BALLOON) \
    $(wildcard include/config/BALLOON_COMPACTION) \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/dma.h \
  /root/linux-sm8450-liuqin/include/asm-generic/dma.h \
  /root/linux-sm8450-liuqin/include/linux/psci.h \
    $(wildcard include/config/ARM_PSCI_FW) \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/smp_plat.h \
  /root/linux-sm8450-liuqin/include/linux/kthread.h \
  /root/linux-sm8450-liuqin/include/linux/scatterlist.h \
    $(wildcard include/config/NEED_SG_DMA_LENGTH) \
    $(wildcard include/config/NEED_SG_DMA_FLAGS) \
    $(wildcard include/config/DEBUG_SG) \
    $(wildcard include/config/SGL_ALLOC) \
    $(wildcard include/config/ARCH_NO_SG_CHAIN) \
    $(wildcard include/config/SG_POOL) \
  /root/linux-sm8450-liuqin/include/linux/u64_stats_sync.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/local64.h \
  /root/linux-sm8450-liuqin/include/asm-generic/local64.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/local.h \
  /root/linux-sm8450-liuqin/include/asm-generic/local.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/spi/spi.h \
  /root/linux-sm8450-liuqin/include/linux/regulator/consumer.h \
    $(wildcard include/config/REGULATOR) \
  /root/linux-sm8450-liuqin/include/linux/suspend.h \
    $(wildcard include/config/VT) \
    $(wildcard include/config/HIBERNATION_SNAPSHOT_DEV) \
    $(wildcard include/config/PM_SLEEP_DEBUG) \
    $(wildcard include/config/PM_AUTOSLEEP) \
  /root/linux-sm8450-liuqin/include/linux/swap.h \
    $(wildcard include/config/THP_SWAP) \
  /root/linux-sm8450-liuqin/include/linux/memcontrol.h \
    $(wildcard include/config/MEMCG_NMI_SAFETY_REQUIRES_ATOMIC) \
  /root/linux-sm8450-liuqin/include/linux/cgroup.h \
    $(wildcard include/config/DEBUG_CGROUP_REF) \
    $(wildcard include/config/CGROUP_CPUACCT) \
    $(wildcard include/config/SOCK_CGROUP_DATA) \
    $(wildcard include/config/CGROUP_DATA) \
    $(wildcard include/config/CGROUP_BPF) \
  /root/linux-sm8450-liuqin/include/uapi/linux/cgroupstats.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/taskstats.h \
  /root/linux-sm8450-liuqin/include/linux/ns_common.h \
  /root/linux-sm8450-liuqin/include/linux/nsproxy.h \
  /root/linux-sm8450-liuqin/include/linux/user_namespace.h \
    $(wildcard include/config/INOTIFY_USER) \
    $(wildcard include/config/FANOTIFY) \
    $(wildcard include/config/BINFMT_MISC) \
    $(wildcard include/config/PERSISTENT_KEYRINGS) \
  /root/linux-sm8450-liuqin/include/linux/rculist_nulls.h \
  /root/linux-sm8450-liuqin/include/linux/kernel_stat.h \
  /root/linux-sm8450-liuqin/include/linux/cgroup-defs.h \
    $(wildcard include/config/CGROUP_NET_CLASSID) \
    $(wildcard include/config/CGROUP_NET_PRIO) \
  /root/linux-sm8450-liuqin/include/linux/bpf-cgroup-defs.h \
    $(wildcard include/config/BPF_LSM) \
  /root/linux-sm8450-liuqin/include/linux/psi_types.h \
  /root/linux-sm8450-liuqin/include/linux/cgroup_subsys.h \
    $(wildcard include/config/CGROUP_DEVICE) \
    $(wildcard include/config/CGROUP_FREEZER) \
    $(wildcard include/config/CGROUP_PERF) \
    $(wildcard include/config/CGROUP_HUGETLB) \
    $(wildcard include/config/CGROUP_PIDS) \
    $(wildcard include/config/CGROUP_RDMA) \
    $(wildcard include/config/CGROUP_MISC) \
    $(wildcard include/config/CGROUP_DMEM) \
    $(wildcard include/config/CGROUP_DEBUG) \
  /root/linux-sm8450-liuqin/include/linux/cgroup_refcnt.h \
  /root/linux-sm8450-liuqin/include/linux/page_counter.h \
  /root/linux-sm8450-liuqin/include/linux/vmpressure.h \
  /root/linux-sm8450-liuqin/include/linux/eventfd.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/eventfd.h \
  /root/linux-sm8450-liuqin/include/linux/writeback.h \
  /root/linux-sm8450-liuqin/include/linux/flex_proportions.h \
  /root/linux-sm8450-liuqin/include/linux/backing-dev-defs.h \
  /root/linux-sm8450-liuqin/include/linux/blk_types.h \
    $(wildcard include/config/FAIL_MAKE_REQUEST) \
    $(wildcard include/config/BLK_CGROUP_IOCOST) \
    $(wildcard include/config/BLK_INLINE_ENCRYPTION) \
    $(wildcard include/config/BLK_DEV_INTEGRITY) \
  /root/linux-sm8450-liuqin/include/linux/bvec.h \
  /root/linux-sm8450-liuqin/include/linux/highmem.h \
  /root/linux-sm8450-liuqin/include/linux/cacheflush.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/cacheflush.h \
  /root/linux-sm8450-liuqin/include/linux/kgdb.h \
    $(wildcard include/config/HAVE_ARCH_KGDB) \
    $(wildcard include/config/KGDB) \
    $(wildcard include/config/KGDB_HONOUR_BLOCKLIST) \
  /root/linux-sm8450-liuqin/include/linux/kprobes.h \
    $(wildcard include/config/KRETPROBE_ON_RETHOOK) \
    $(wildcard include/config/OPTPROBES) \
    $(wildcard include/config/KPROBES_ON_FTRACE) \
  /root/linux-sm8450-liuqin/include/linux/ftrace.h \
    $(wildcard include/config/HAVE_FUNCTION_GRAPH_FREGS) \
    $(wildcard include/config/FUNCTION_TRACER) \
    $(wildcard include/config/HAVE_DYNAMIC_FTRACE_WITH_ARGS) \
    $(wildcard include/config/HAVE_FTRACE_REGS_HAVING_PT_REGS) \
    $(wildcard include/config/HAVE_REGS_AND_STACK_ACCESS_API) \
    $(wildcard include/config/DYNAMIC_FTRACE_WITH_REGS) \
    $(wildcard include/config/DYNAMIC_FTRACE_WITH_ARGS) \
    $(wildcard include/config/DYNAMIC_FTRACE_WITH_DIRECT_CALLS) \
    $(wildcard include/config/STACK_TRACER) \
    $(wildcard include/config/DYNAMIC_FTRACE_WITH_CALL_OPS) \
    $(wildcard include/config/FRAME_POINTER) \
    $(wildcard include/config/FUNCTION_GRAPH_RETVAL) \
    $(wildcard include/config/FTRACE_SYSCALLS) \
  /root/linux-sm8450-liuqin/include/linux/trace_recursion.h \
    $(wildcard include/config/FTRACE_RECORD_RECURSION) \
    $(wildcard include/config/FTRACE_VALIDATE_RCU_IS_WATCHING) \
  /root/linux-sm8450-liuqin/include/linux/trace_clock.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/trace_clock.h \
  /root/linux-sm8450-liuqin/include/asm-generic/trace_clock.h \
  /root/linux-sm8450-liuqin/include/linux/kallsyms.h \
    $(wildcard include/config/KALLSYMS_ALL) \
  /root/linux-sm8450-liuqin/include/linux/ptrace.h \
  /root/linux-sm8450-liuqin/include/linux/pid_namespace.h \
    $(wildcard include/config/MEMFD_CREATE) \
    $(wildcard include/config/PID_NS) \
  /root/linux-sm8450-liuqin/include/uapi/linux/ptrace.h \
  /root/linux-sm8450-liuqin/include/linux/seccomp.h \
    $(wildcard include/config/HAVE_ARCH_SECCOMP_FILTER) \
    $(wildcard include/config/SECCOMP_FILTER) \
    $(wildcard include/config/CHECKPOINT_RESTORE) \
    $(wildcard include/config/SECCOMP_CACHE_DEBUG) \
  /root/linux-sm8450-liuqin/include/uapi/linux/seccomp.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/seccomp.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/unistd_compat_32.h \
  /root/linux-sm8450-liuqin/include/asm-generic/seccomp.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/unistd.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/unistd.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/unistd_64.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/ftrace.h \
  /root/linux-sm8450-liuqin/include/linux/compat.h \
    $(wildcard include/config/ARCH_HAS_SYSCALL_WRAPPER) \
    $(wildcard include/config/X86_X32_ABI) \
    $(wildcard include/config/COMPAT_OLD_SIGACTION) \
    $(wildcard include/config/ODD_RT_SIGACTION) \
  /root/linux-sm8450-liuqin/include/linux/sem.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/sem.h \
  /root/linux-sm8450-liuqin/include/linux/ipc.h \
  /root/linux-sm8450-liuqin/include/linux/rhashtable-types.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/ipc.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/ipcbuf.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/ipcbuf.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/sembuf.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/sembuf.h \
  /root/linux-sm8450-liuqin/include/linux/socket.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/socket.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/socket.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/uapi/asm/sockios.h \
  /root/linux-sm8450-liuqin/include/uapi/asm-generic/sockios.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/sockios.h \
  /root/linux-sm8450-liuqin/include/linux/uio.h \
    $(wildcard include/config/ARCH_HAS_COPY_MC) \
  /root/linux-sm8450-liuqin/include/uapi/linux/uio.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/socket.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/if.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/libc-compat.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/hdlc/ioctl.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/aio_abi.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/syscall_wrapper.h \
  /root/linux-sm8450-liuqin/include/linux/objpool.h \
  /root/linux-sm8450-liuqin/include/linux/rethook.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/kprobes.h \
  /root/linux-sm8450-liuqin/include/asm-generic/kprobes.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/kgdb.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/asm/debug-monitors.h \
  /root/linux-sm8450-liuqin/include/asm-generic/cacheflush.h \
  /root/linux-sm8450-liuqin/include/linux/kmsan.h \
  /root/linux-sm8450-liuqin/include/linux/dma-direction.h \
  /root/linux-sm8450-liuqin/include/linux/highmem-internal.h \
  /root/linux-sm8450-liuqin/include/linux/pagevec.h \
  /root/linux-sm8450-liuqin/include/linux/bio.h \
    $(wildcard include/config/BLK_DEV_ZONED) \
  /root/linux-sm8450-liuqin/include/linux/mempool.h \
  /root/linux-sm8450-liuqin/include/linux/pagemap.h \
  /root/linux-sm8450-liuqin/include/linux/hugetlb_inline.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/mempolicy.h \
  /root/linux-sm8450-liuqin/include/linux/freezer.h \
  /root/linux-sm8450-liuqin/include/uapi/regulator/regulator.h \
  /root/linux-sm8450-liuqin/include/linux/i2c.h \
    $(wildcard include/config/I2C) \
    $(wildcard include/config/I2C_SLAVE) \
    $(wildcard include/config/I2C_BOARDINFO) \
    $(wildcard include/config/I2C_MUX) \
  /root/linux-sm8450-liuqin/include/linux/rtmutex.h \
    $(wildcard include/config/DEBUG_RT_MUTEXES) \
  /root/linux-sm8450-liuqin/include/linux/irqdomain.h \
    $(wildcard include/config/IRQ_DOMAIN_NOMAP) \
  /root/linux-sm8450-liuqin/include/linux/irqdomain_defs.h \
  /root/linux-sm8450-liuqin/include/linux/of.h \
    $(wildcard include/config/OF_DYNAMIC) \
    $(wildcard include/config/SPARC) \
    $(wildcard include/config/OF_PROMTREE) \
    $(wildcard include/config/OF_KOBJ) \
    $(wildcard include/config/OF_NUMA) \
    $(wildcard include/config/OF_OVERLAY) \
  /root/linux-sm8450-liuqin/include/uapi/linux/i2c.h \
  /root/linux-sm8450-liuqin/include/linux/delay.h \
  /root/linux-sm8450-liuqin/arch/arm64/include/generated/asm/delay.h \
  /root/linux-sm8450-liuqin/include/asm-generic/delay.h \
  /root/linux-sm8450-liuqin/include/linux/input.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/input.h \
  /root/linux-sm8450-liuqin/include/uapi/linux/input-event-codes.h \
  /root/linux-sm8450-liuqin/include/linux/input/mt.h \
  /root/linux-sm8450-liuqin/include/linux/of_irq.h \
    $(wildcard include/config/PPC_PMAC) \
    $(wildcard include/config/OF_IRQ) \
  /root/linux-sm8450-liuqin/include/linux/gpio.h \
    $(wildcard include/config/GPIOLIB_LEGACY) \

p60thp_input.o: $(deps_p60thp_input.o)

$(deps_p60thp_input.o):
