/*
** State and stack handling.
** Copyright (C) 2005-2026 Mike Pall. See Copyright Notice in luajit.h
**
** Portions taken verbatim or adapted from the Lua interpreter.
** Copyright (C) 1994-2008 Lua.org, PUC-Rio. See Copyright Notice in lua.h
*/

#define lj_state_c
#define LUA_CORE

#include "lj_obj.h"
#include "lj_gc.h"
#include "lj_err.h"
#include "lj_buf.h"
#include "lj_str.h"
#include "lj_tab.h"
#include "lj_func.h"
#include "lj_meta.h"
#include "lj_state.h"
#include "lj_debug.h"
#include "lj_strfmt.h"
#include "lj_vm.h"
#include "lj_frame.h"
#if LJ_HASFFI
#include "lj_ctype.h"
#endif
#include "lj_trace.h"
#include "lj_dispatch.h"
#include "lj_vm.h"
#include "lj_prng.h"
#include "lj_lex.h"
#include "lj_alloc.h"
#include "luajit.h"

/* -- Stack handling ------------------------------------------------------ */

/* Stack sizes. */
#define LJ_STACK_MIN	LUA_MINSTACK	/* Min. stack size. */
#define LJ_STACK_MAX	LUAI_MAXSTACK	/* Max. stack size. */
#define LJ_STACK_START	(2*LJ_STACK_MIN)	/* Starting stack size. */
#define LJ_STACK_MAXEX	(LJ_STACK_MAX + 1 + LJ_STACK_EXTRA)
#define LJ_STACK_ERREX	(1 + 2*LJ_STACK_MIN)	/* Extra for error handling. */

/* Explanation for LJ_STACK_EXTRA:
**
** Calls to metamethods store their arguments beyond the current top
** without checking for the stack limit. This avoids stack resizes which
** would invalidate passed TValue pointers. The stack check is performed
** later by the function header. This can safely resize the stack or raise
** an error. Thus we need some extra slots beyond the current stack limit.
**
** Most metamethods need 4 slots above top (cont, mobj, arg1, arg2) plus
** one extra slot if mobj is not a function. Only lj_meta_tset needs 5
** slots above top, but then mobj is always a function. So we can get by
** with 5 extra slots.
** LJ_FR2: We need 2 more slots for the frame PC and the continuation PC.
**
** Explanation for LJ_STACK_ERREX:
**
** The 1 is space for the error message, and 2 * LJ_STACK_MIN is for
** the lj_state_checkstack() call in lj_err_run().
*/

/* Resize stack slots and adjust pointers in state. */
static void resizestack(lua_State *L, MSize n)
{
  TValue *st, *oldst = tvref(L->stack);
  ptrdiff_t delta;
  MSize oldsize = L->stacksize;
  MSize realsize = n + 1 + LJ_STACK_EXTRA;
  GCobj *up;
  lj_assertL((MSize)(tvref(L->maxstack)-oldst) == L->stacksize-LJ_STACK_EXTRA-1,
	     "inconsistent stack size");
  st = (TValue *)lj_mem_realloc(L, tvref(L->stack),
				(MSize)(oldsize*sizeof(TValue)),
				(MSize)(realsize*sizeof(TValue)));
  setmref(L->stack, st);
  delta = (char *)st - (char *)oldst;
  setmref(L->maxstack, st + n);
  while (oldsize < realsize)  /* Clear new slots. */
    setnilV(st + oldsize++);
  L->stacksize = realsize;
  if ((size_t)(mref(G(L)->jit_base, char) - (char *)oldst) < (size_t)oldsize * sizeof(TValue))
    setmref(G(L)->jit_base, mref(G(L)->jit_base, char) + delta);
  L->base = (TValue *)((char *)L->base + delta);
  L->top = (TValue *)((char *)L->top + delta);
  for (up = gcref(L->openupval); up != NULL; up = gcnext(up))
    setmref(gco2uv(up)->v, (TValue *)((char *)uvval(gco2uv(up)) + delta));
}

/* Relimit stack after error, in case the limit was overdrawn. */
void lj_state_relimitstack(lua_State *L)
{
  if (L->stacksize > LJ_STACK_MAXEX &&
      L->top-tvref(L->stack) < LJ_STACK_MAX - 1 - LJ_STACK_ERREX)
    resizestack(L, LJ_STACK_MAX);
}

/* Try to shrink the stack (called from GC). */
void lj_state_shrinkstack(lua_State *L, MSize used)
{
  if (L->stacksize > LJ_STACK_MAXEX)
    return;  /* Avoid stack shrinking while handling stack overflow. */
  if (4*used < L->stacksize &&
      2*(LJ_STACK_START+LJ_STACK_EXTRA) < L->stacksize &&
      /* Don't shrink stack of live trace. */
      (tvref(G(L)->jit_base) == NULL || obj2gco(L) != gcref(G(L)->cur_L)))
    resizestack(L, L->stacksize >> 1);
}

/* Try to grow stack. */
void LJ_FASTCALL lj_state_growstack(lua_State *L, MSize need)
{
  MSize n = L->stacksize + need;
  if (LJ_LIKELY(n < LJ_STACK_MAX)) {  /* The stack can grow as requested. */
    if (n < 2 * L->stacksize) {  /* Try to double the size. */
      n = 2 * L->stacksize;
      if (n > LJ_STACK_MAX)
	n = LJ_STACK_MAX;
    }
    resizestack(L, n);
  } else {  /* Request would overflow. Raise a stack overflow error. */
    if (LJ_HASJIT) {
      TValue *base = tvref(G(L)->jit_base);
      if (base) L->base = base;
    }
    if (curr_funcisL(L)) {
      L->top = curr_topL(L);
      if (L->top > tvref(L->maxstack)) {
	/* The current Lua frame violates the stack, so replace it with a
	** dummy. This can happen when BC_IFUNCF is trying to grow the stack.
	*/
	L->top = L->base;
	setframe_gc(L->base - 1 - LJ_FR2, obj2gco(L), LJ_TTHREAD);
      }
    }
    if (L->stacksize <= LJ_STACK_MAXEX) {
      /* An error handler might want to inspect the stack overflow error, but
      ** will need some stack space to run in. We give it a stack size beyond
      ** the normal limit in order to do so, then rely on lj_state_relimitstack
      ** calls during unwinding to bring us back to a conventional stack size.
      */
      resizestack(L, LJ_STACK_MAX + LJ_STACK_ERREX);
      lj_err_stkov(L);  /* May invoke an error handler. */
    } else {
      /* If we're here, then the stack overflow error handler is requesting
      ** to grow the stack even further. We have no choice but to abort the
      ** error handler.
      */
      GCstr *em = lj_err_str(L, LJ_ERR_STKOV);  /* Might OOM. */
      setstrV(L, L->top++, em);  /* There is always space to push an error. */
      lj_err_throw(L, LUA_ERRERR);  /* Does not invoke an error handler. */
    }
  }
}

void LJ_FASTCALL lj_state_growstack1(lua_State *L)
{
  lj_state_growstack(L, 1);
}

static TValue *cpgrowstack(lua_State *co, lua_CFunction dummy, void *ud)
{
  UNUSED(dummy);
  lj_state_growstack(co, *(MSize *)ud);
  return NULL;
}

int LJ_FASTCALL lj_state_cpgrowstack(lua_State *L, MSize need)
{
  return lj_vm_cpcall(L, NULL, &need, cpgrowstack);
}

/* Allocate basic stack for new state. */
static void stack_init(lua_State *L1, lua_State *L)
{
  TValue *stend, *st = lj_mem_newvec(L, LJ_STACK_START+LJ_STACK_EXTRA, TValue);
  setmref(L1->stack, st);
  L1->stacksize = LJ_STACK_START + LJ_STACK_EXTRA;
  stend = st + L1->stacksize;
  setmref(L1->maxstack, stend - LJ_STACK_EXTRA - 1);
  setthreadV(L1, st++, L1);  /* Needed for curr_funcisL() on empty stack. */
  if (LJ_FR2) setnilV(st++);
  L1->base = L1->top = st;
  while (st < stend)  /* Clear new slots. */
    setnilV(st++);
}

/* -- State handling ------------------------------------------------------ */

/* Open parts that may cause memory-allocation errors. */
static TValue *cpluaopen(lua_State *L, lua_CFunction dummy, void *ud)
{
  global_State *g = G(L);
  UNUSED(dummy);
  UNUSED(ud);
  stack_init(L, L);
  /* NOBARRIER: State initialization, all objects are white. */
  setgcref(L->env, obj2gco(lj_tab_new(L, 0, LJ_MIN_GLOBAL)));
  settabV(L, registry(L), lj_tab_new(L, 0, LJ_MIN_REGISTRY));
  lj_str_init(L);
  lj_meta_init(L);
  lj_lex_init(L);
  fixstring(lj_err_str(L, LJ_ERR_ERRMEM));  /* Preallocate memory error msg. */
  fixstring(lj_err_str(L, LJ_ERR_ERRERR));  /* Preallocate err in err msg. */
  g->gc.threshold = 4*g->gc.total;
#if LJ_HASFFI
  lj_ctype_initfin(L);
#endif
  lj_trace_initstate(g);
  lj_err_verify();
  setgcref(g->vmthref, obj2gco(lj_state_new(L)));
  return NULL;
}

/* -- To-be-closed variables (<close>, Lua 5.4) --------------------------- */

/* Upper bound for pending entries per thread, far above any realistic
** nesting depth (4 bytes each, so at most 16 MB in the pathological case).
*/
#define LJ_MAX_TBC		0x400000

/* Entry offsets are used instead of pointers because the stack may be
** reallocated by any metamethod call or stack growth. */
#define tbc_ofs(L, o)		((uint32_t)((o) - tvref((L)->stack)))
#define tbc_slot(L, ofs)	(tvref((L)->stack) + (ofs))

/* Raise the reference implementation's error for a value that cannot be
** closed: a to-be-closed variable must be nil, false or have __close. The
** location is the current instruction, like lj_err_msg() reports it, not the
** caller of the enclosing C function.
*/
static LJ_NOINLINE void tbc_nonclosable(lua_State *L, BCReg kidx)
{
  /* The name of the variable is a string constant of the running function,
  ** named by the D operand of BC_TBC (same encoding as BC_KSTR). */
  GCstr *name = gco2str(proto_kgc(curr_proto(L), ~(ptrdiff_t)kidx));
  lj_debug_addloc(L, lj_strfmt_pushf(L,
    "variable '%s' got a non-closable value", strdata(name)),
    L->base-1, NULL);
  lj_err_run(L);
}

/* Register the to-be-closed variable at o (BC_TBC). nil and false are
** accepted without a __close metamethod and need no bookkeeping, exactly
** like the reference does, so they cost nothing at scope exit.
*/
void lj_state_tbcopen(lua_State *L, TValue *o, BCReg kidx)
{
  if (!tvisnil(o) && !tvisfalse(o)) {
    if (curr_funcisL(L))  /* The interpreter does not keep L->top current. */
      L->top = L->base + curr_proto(L)->framesize;
    if (tvisnil(lj_meta_lookup(L, o, MM_close)))
      tbc_nonclosable(L, kidx);
    if (L->ntbc >= L->sizetbc) {  /* Grow the bookkeeping array. */
      uint32_t newsize = L->sizetbc ? L->sizetbc + L->sizetbc : 4;
      if (newsize > LJ_MAX_TBC)
	lj_err_mem(L);
      lj_mem_reallocvec(L, L->tbcvec, L->sizetbc, newsize, uint32_t);
      L->sizetbc = newsize;
    }
    L->tbcvec[L->ntbc++] = tbc_ofs(L, o);
  }
}

/* Close all pending to-be-closed variables at or above level, in reverse
** declaration order. An entry is dropped before its __close runs, so a
** failing metamethod cannot close the same variable twice; the remaining
** ones are closed by the error path instead.
*/
void LJ_FASTCALL lj_state_closetbc(lua_State *L, TValue *level)
{
  uint32_t lim = tbc_ofs(L, level);
  ptrdiff_t savetop;
  if (L->ntbc == 0 || L->tbcvec[L->ntbc-1] < lim)
    return;
  /* The interpreter does not keep L->top current, so the metamethod call is
  ** set up above the registers of the current frame, and the previous value
  ** of L->top is restored afterwards. Both are kept as offsets, because the
  ** call may reallocate the stack.
  */
  savetop = savestack(L, L->top);
  if (curr_funcisL(L))
    L->top = L->base + curr_proto(L)->framesize;
  lj_state_checkstack(L, LUA_MINSTACK);
  while (L->ntbc > 0 && L->tbcvec[L->ntbc-1] >= lim) {
    TValue *o = tbc_slot(L, L->tbcvec[--L->ntbc]);
    lj_meta_close(L, o, NULL);  /* Normal exit: no error object. */
  }
  L->top = restorestack(L, savetop);
}

/* Close everything at or above level: pending to-be-closed variables first
** (their metamethods may run Lua code and move the stack), then the open
** upvalues of that range. Same order as luaF_close() in the reference.
*/
void LJ_FASTCALL lj_state_close(lua_State *L, TValue *level)
{
  ptrdiff_t ofs = savestack(L, level);
  lj_state_closetbc(L, level);
  lj_func_closeuv(L, restorestack(L, ofs));
}

/* Close pending to-be-closed variables at or above level while an error is
** propagating. The pending error object must be at L->top-1 on entry and is
** left there for the unwinder. Each __close runs in its own protected call:
** if one of them raises, the new error object replaces the pending one and
** closing continues, which is what luaD_closeprotected() does in the
** reference implementation.
*/
void lj_state_closetbc_protected(lua_State *L, TValue *level)
{
  uint32_t lim = tbc_ofs(L, level);
  uint32_t errofs;
  if (L->ntbc == 0 || L->tbcvec[L->ntbc-1] < lim)
    return;
  lj_state_checkstack(L, 3+LJ_FR2);  /* May grow the stack, so use offsets. */
  lj_trace_abort(G(L));
  errofs = tbc_ofs(L, L->top-1);  /* Pending error object. */
  while (L->ntbc > 0 && L->tbcvec[L->ntbc-1] >= lim) {
    TValue *o = tbc_slot(L, L->tbcvec[--L->ntbc]);
    TValue *err = tbc_slot(L, errofs);
    TValue *base = err+1;  /* Function goes right above the error object. */
    cTValue *mo = lj_meta_lookup(L, o, MM_close);
    int status;
    if (tvisnil(mo))  /* Unreachable: closability was checked on entry. */
      continue;
    copyTV(L, base, mo);  /* Function. */
    if (LJ_FR2) setnilV(base+1);
    copyTV(L, base+1+LJ_FR2, o);  /* Argument #1: the variable value. */
    copyTV(L, base+2+LJ_FR2, err);  /* Argument #2: pending error. */
    L->top = base+3+LJ_FR2;
    status = lj_vm_pcall(L, base+1+LJ_FR2, 0+1, 0);  /* 0: no error handler. */
    if (status)  /* __close raised: its error replaces the pending one. */
      copyTV(L, tbc_slot(L, errofs), L->top-1);
    L->top = tbc_slot(L, errofs) + 1;  /* Restore |...|error|. */
  }
}

/* Close the pending to-be-closed variables of a suspended thread, running
** their __close metamethods on the current thread with nil as the error
** object (a suspended coroutine has no pending error). Each call is
** protected: a failing __close is reported to the caller and its error object
** is then passed to the remaining ones, like lua_closethread() does.
** Returns 0 with the stack unchanged, or 1 with the error object pushed on
** top of it.
*/
int lj_state_closetbcthread(lua_State *L, lua_State *co)
{
  ptrdiff_t errofs, entrypt;
  int status = 0;
  if (co->ntbc == 0)
    return 0;
  entrypt = savestack(L, L->top);
  lj_state_checkstack(L, 4+LJ_FR2);
  setnilV(L->top);  /* Slot holding the pending error object. */
  L->top++;
  errofs = savestack(L, L->top-1);
  while (co->ntbc > 0) {
    TValue *o = tbc_slot(co, co->tbcvec[--co->ntbc]);
    TValue *err = restorestack(L, errofs);
    TValue *base = err+1;  /* Function goes right above the error object. */
    cTValue *mo = lj_meta_lookup(L, o, MM_close);
    if (tvisnil(mo))  /* Unreachable: closability was checked on entry. */
      continue;
    copyTV(L, base, mo);  /* Function. */
    if (LJ_FR2) setnilV(base+1);
    copyTV(L, base+1+LJ_FR2, o);  /* Argument #1: the variable value. */
    copyTV(L, base+2+LJ_FR2, err);  /* Argument #2: pending error. */
    L->top = base+3+LJ_FR2;
    if (lj_vm_pcall(L, base+1+LJ_FR2, 0+1, 0)) {  /* 0: no error handler. */
      status = 1;
      copyTV(L, restorestack(L, errofs), L->top-1);
    }
    L->top = restorestack(L, errofs) + 1;  /* Restore |...|error|. */
  }
  if (status) {  /* Report the error (the last one wins) to the caller. */
    copyTV(L, restorestack(L, entrypt), restorestack(L, errofs));
    L->top = restorestack(L, entrypt) + 1;
  } else {
    L->top = restorestack(L, entrypt);
  }
  return status;
}

/* Moved here from lib_base.c (DEBT-020): the close path needs the interior of
** the coroutine -- status, base/top, open upvalues, stack size -- and reaching
** into it from the standard library made a library file depend on state
** invariants that only lj_state.c keeps.
*/
/* Put a coroutine back into the state a never-started one has, so that it
** reports "dead", refuses to be resumed and stops keeping its frames alive.
**
** Inputs:  co, a coroutine that is neither running nor normal.
** Effects: closes its open upvalues, aborts the trace that was executing in it
**          (the trace chain of the VM is per-global, so the abort is what keeps
**          the metadata sound), releases the function it was created with and
**          shrinks the stack back to the initial size.
**
** Lua 5.4 also runs the pending to-be-closed variables of the thread; that is
** done by the caller (coroutine_close -> lj_state_closetbcthread) before this
** reset, because the __close metamethods have to run while the frames of the
** coroutine are still intact.
*/
void lj_state_coreset(lua_State *co)
{
  global_State *g = G(co);
  if (gcref(co->openupval) != NULL) {
    lj_func_closeuv(co, tvref(co->stack));
    lj_trace_abort(g);
    lj_assertG(gcref(co->openupval) == NULL, "stale open upvalues");
  }
  setnilV(tvref(co->stack) + 1 + LJ_FR2);  /* Drop the start function. */
  co->status = LUA_OK;
  co->base = co->top = tvref(co->stack) + 1 + LJ_FR2;
  lj_state_shrinkstack(co, 1 + LJ_FR2);
}

#if LJ_54LIB
/* Lua 5.4 coroutine.close(co), after the argument and self checks: release what
** a stopped coroutine still holds.
**
** Results, matching the reference exactly:
**   * dead after an error   -> false, the error object (once; a second close
**                              returns true, because the error was consumed);
**   * dead or suspended     -> true, and the coroutine is no longer resumable;
**   * the running coroutine -> rejected by the caller ("cannot close a running
**                              coroutine"), because that test is about L itself;
**   * a coroutine that is waiting inside another resume ("normal")
**                           -> error "cannot close a normal coroutine".
**
** Returns the number of results pushed at L->base.
*/
LJ_FUNC int lj_state_coclose(lua_State *L, lua_State *co)
{
  /* Same test as coroutine_status(): a live frame above the base of a thread
  ** that has not yielded means it is the parent of the current coroutine. */
  if (co->status == LUA_OK && co->base > tvref(co->stack)+1+LJ_FR2)
    lj_err_caller(L, LJ_ERR_CCLOSENORM);
  L->top = L->base;  /* Drop the argument; results are pushed from here. */
  if (co->status > LUA_YIELD && co->top > tvref(co->stack)+1+LJ_FR2) {
    /* The coroutine died with an error, which it left on top of its stack.
    ** Pending to-be-closed variables were already closed while unwinding. */
    setboolV(L->top++, 0);
    copyTV(L, L->top++, co->top-1);
    lj_state_coreset(co);
    return 2;
  }
  if (lj_state_closetbcthread(L, co)) {
    /* A __close raised: report it like the reference, with the error object
    ** pushed above the false by the helper. */
    copyTV(L, L->base+1, L->base);
    setboolV(L->base, 0);
    L->top = L->base+2;
    lj_state_coreset(co);
    return 2;
  }
  lj_state_coreset(co);
  setboolV(L->top++, 1);
  return 1;
}
#endif

/* Release the bookkeeping array of a thread without running any __close.
** Used when a thread is torn down or reseted by the garbage collector.
*/
void lj_state_tbcfree(lua_State *L)
{
  if (L->tbcvec)
    lj_mem_free(G(L), L->tbcvec, L->sizetbc * (GCSize)sizeof(uint32_t));
  L->tbcvec = NULL;
  L->ntbc = L->sizetbc = 0;
}

static void close_state(lua_State *L)
{
  global_State *g = G(L);
  lj_func_closeuv(L, tvref(L->stack));
#if LJ_TABGC
  if (g->gc.tabfin)
    lj_mem_freevec(g, g->gc.tabfin, g->gc.fincap, GCRef);
#endif
  lj_gc_freeall(g);
  lj_assertG(gcref(g->gc.root) == obj2gco(L),
	     "main thread is not first GC object");
  lj_assertG(g->str.num == 0, "leaked %d strings", g->str.num);
  lj_trace_freestate(g);
#if LJ_HASFFI
  lj_ctype_freestate(g);
#endif
  lj_str_freetab(g);
  lj_buf_free(g, &g->tmpbuf);
  lj_state_tbcfree(L);
  lj_mem_freevec(g, tvref(L->stack), L->stacksize, TValue);
#if LJ_64
  if (mref(g->gc.lightudseg, uint32_t)) {
    MSize segnum = g->gc.lightudnum ? (2 << lj_fls(g->gc.lightudnum)) : 2;
    lj_mem_freevec(g, mref(g->gc.lightudseg, uint32_t), segnum, uint32_t);
  }
#endif
  lj_assertG(g->gc.total == sizeof(GG_State),
	     "memory leak of %lld bytes",
	     (long long)(g->gc.total - sizeof(GG_State)));
#ifndef LUAJIT_USE_SYSMALLOC
  if (g->allocf == lj_alloc_f)
    lj_alloc_destroy(g->allocd);
  else
#endif
    g->allocf(g->allocd, G2GG(g), sizeof(GG_State), 0);
}

#if LJ_64 && !LJ_GC64 && !(defined(LUAJIT_USE_VALGRIND) && defined(LUAJIT_USE_SYSMALLOC))
lua_State *lj_state_newstate(lua_Alloc allocf, void *allocd)
#else
LUA_API lua_State *lua_newstate(lua_Alloc allocf, void *allocd)
#endif
{
  PRNGState prng;
  GG_State *GG;
  lua_State *L;
  global_State *g;
  /* We need the PRNG for the memory allocator, so initialize this first. */
  if (!lj_prng_seed_secure(&prng)) {
    lj_assertX(0, "secure PRNG seeding failed");
    /* Can only return NULL here, so this errors with "not enough memory". */
    return NULL;
  }
#ifndef LUAJIT_USE_SYSMALLOC
  if (allocf == LJ_ALLOCF_INTERNAL) {
    allocd = lj_alloc_create(&prng);
    if (!allocd) return NULL;
    allocf = lj_alloc_f;
  }
#endif
  GG = (GG_State *)allocf(allocd, NULL, 0, sizeof(GG_State));
  if (GG == NULL) return NULL;
  if (!checkptrGC(GG)) {
    allocf(allocd, GG, sizeof(GG_State), 0);
    return NULL;
  }
  memset(GG, 0, sizeof(GG_State));
  L = &GG->L;
  g = &GG->g;
  L->gct = ~LJ_TTHREAD;
  L->marked = LJ_GC_WHITE0 | LJ_GC_FIXED | LJ_GC_SFIXED;  /* Prevent free. */
  L->dummy_ffid = FF_C;
  setmref(L->glref, g);
  g->gc.currentwhite = LJ_GC_WHITE0 | LJ_GC_FIXED;
  g->strempty.marked = LJ_GC_WHITE0;
  g->strempty.gct = ~LJ_TSTR;
  g->allocf = allocf;
  g->allocd = allocd;
  g->prng = prng;
#ifndef LUAJIT_USE_SYSMALLOC
  if (allocf == lj_alloc_f) {
    lj_alloc_setprng(allocd, &g->prng);
  }
#endif
  setgcref(g->mainthref, obj2gco(L));
  setgcref(g->uvhead.prev, obj2gco(&g->uvhead));
  setgcref(g->uvhead.next, obj2gco(&g->uvhead));
  g->str.mask = ~(MSize)0;
  setnilV(registry(L));
  setnilV(&g->nilnode.val);
  setnilV(&g->nilnode.key);
#if !LJ_GC64
  setmref(g->nilnode.freetop, &g->nilnode);
#endif
  lj_buf_init(NULL, &g->tmpbuf);
  g->gc.state = GCSpause;
  setgcref(g->gc.root, obj2gco(L));
  setmref(g->gc.sweep, &g->gc.root);
  g->gc.total = sizeof(GG_State);
  g->gc.pause = LUAI_GCPAUSE;
  g->gc.stepmul = LUAI_GCMUL;
  lj_dispatch_init((GG_State *)L);
  L->status = LUA_ERRERR+1;  /* Avoid touching the stack upon memory error. */
  if (lj_vm_cpcall(L, NULL, NULL, cpluaopen) != 0) {
    /* Memory allocation error: free partial state. */
    close_state(L);
    return NULL;
  }
  L->status = LUA_OK;
  L->exdata = NULL;  /* No user extra data in a fresh main thread. */
  L->exdata2 = NULL;
  return L;
}

static TValue *cpfinalize(lua_State *L, lua_CFunction dummy, void *ud)
{
  UNUSED(dummy);
  UNUSED(ud);
  lj_gc_finalize_cdata(L);
  lj_gc_finalize_udata(L);
  /* Frame pop omitted. */
  return NULL;
}

LUA_API void lua_close(lua_State *L)
{
  global_State *g = G(L);
  int i;
  L = mainthread(g);  /* Only the main thread can be closed. */
#if LJ_HASPROFILE
  luaJIT_profile_stop(L);
#endif
  setgcrefnull(g->cur_L);
  lj_func_closeuv(L, tvref(L->stack));
#if LJ_TABGC
  lj_gc_closetabs(g);
#endif
  lj_gc_separateudata(g, 1);  /* Separate udata which have GC metamethods. */
#if LJ_HASJIT
  G2J(g)->flags &= ~JIT_F_ON;
  G2J(g)->state = LJ_TRACE_IDLE;
  lj_dispatch_update(g, 0);
#endif
  for (i = 0;;) {
    hook_enter(g);
    L->status = LUA_OK;
    L->base = L->top = tvref(L->stack) + 1 + LJ_FR2;
    L->cframe = NULL;
    if (lj_vm_cpcall(L, NULL, NULL, cpfinalize) == LUA_OK) {
      if (++i >= 10) break;
      lj_gc_separateudata(g, 1);  /* Separate udata again. */
      if (gcref(g->gc.mmudata) == NULL)  /* Until nothing is left to do. */
	break;
    }
  }
  close_state(L);
}

lua_State *lj_state_new(lua_State *L)
{
  lua_State *L1 = lj_mem_newobj(L, lua_State);
  L1->gct = ~LJ_TTHREAD;
  L1->dummy_ffid = FF_C;
  L1->status = LUA_OK;
  L1->stacksize = 0;
  setmref(L1->stack, NULL);
  L1->cframe = NULL;
  L1->tbcvec = NULL;
  L1->ntbc = L1->sizetbc = 0;
  /* NOBARRIER: The lua_State is new (marked white). */
  setgcrefnull(L1->openupval);
  setmrefr(L1->glref, L->glref);
  setgcrefr(L1->env, L->env);
  stack_init(L1, L);  /* init stack */
  lj_assertL(iswhite(obj2gco(L1)), "new thread object is not white");
  L1->exdata = L->exdata;  /* A child thread inherits the parent's exdata. */
  L1->exdata2 = L->exdata2;
  return L1;
}

void LJ_FASTCALL lj_state_free(global_State *g, lua_State *L)
{
  lj_assertG(L != mainthread(g), "free of main thread");
  if (obj2gco(L) == gcref(g->cur_L))
    setgcrefnull(g->cur_L);
#if LJ_HASFFI
  if (ctype_ctsG(g) && ctype_ctsG(g)->L == L)  /* Avoid dangling cts->L. */
    ctype_ctsG(g)->L = mainthread(g);
#endif
  if (gcref(L->openupval) != NULL) {
    lj_func_closeuv(L, tvref(L->stack));
    lj_trace_abort(g);  /* For aa_uref soundness. */
    lj_assertG(gcref(L->openupval) == NULL, "stale open upvalues");
  }
  lj_state_tbcfree(L);
  lj_mem_freevec(g, tvref(L->stack), L->stacksize, TValue);
  lj_mem_freet(g, L);
}

