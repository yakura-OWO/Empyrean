"""Tiny WGL/OpenGL binding through ctypes (no third-party dependency, Windows only)."""
import ctypes as C
from ctypes import wintypes as W
import re

gdi, user, ogl = C.WinDLL("gdi32"), C.WinDLL("user32"), C.WinDLL("opengl32")
ogl.wglGetProcAddress.restype = C.c_void_p; ogl.wglGetProcAddress.argtypes = [C.c_char_p]
ogl.wglCreateContext.restype = C.c_void_p; ogl.wglCreateContext.argtypes = [C.c_void_p]
ogl.wglMakeCurrent.argtypes = [C.c_void_p, C.c_void_p]
user.CreateWindowExW.restype = C.c_void_p
user.CreateWindowExW.argtypes = [W.DWORD, W.LPCWSTR, W.LPCWSTR, W.DWORD] + [C.c_int] * 4 + [C.c_void_p] * 4
user.GetDC.restype = C.c_void_p; user.GetDC.argtypes = [C.c_void_p]
gdi.ChoosePixelFormat.argtypes = [C.c_void_p, C.c_void_p]; gdi.SetPixelFormat.argtypes = [C.c_void_p, C.c_int, C.c_void_p]

class PFD(C.Structure):
    _fields_ = [("nSize", W.WORD), ("nVersion", W.WORD), ("dwFlags", W.DWORD), ("iPixelType", C.c_byte), ("cColorBits", C.c_byte), ("r", C.c_byte * 13),
                ("cDepthBits", C.c_byte), ("cStencilBits", C.c_byte), ("x", C.c_byte * 3), ("m", W.DWORD * 3)]

def make_context():
    hwnd = user.CreateWindowExW(0, "STATIC", "preview", 0, 0, 0, 16, 16, None, None, None, None)
    dc = user.GetDC(hwnd)
    p = PFD(); p.nSize = C.sizeof(PFD); p.nVersion = 1; p.dwFlags = 0x4 | 0x20 | 0x1; p.cColorBits = 32; p.cDepthBits = 24
    gdi.SetPixelFormat(dc, gdi.ChoosePixelFormat(dc, C.byref(p)), C.byref(p))
    rc = ogl.wglCreateContext(dc)
    if not rc or not ogl.wglMakeCurrent(dc, rc): raise RuntimeError("no OpenGL context")

i, u, f, d, p, v = C.c_int, C.c_uint, C.c_float, C.c_double, C.c_void_p, None
SIG = {
    "GetString": (p, u), "GetError": (u,), "Enable": (v, u), "Disable": (v, u), "Viewport": (v, i, i, i, i), "ClearColor": (v, f, f, f, f), "Clear": (v, u), "Finish": (v,),
    "GenTextures": (v, i, p), "BindTexture": (v, u, u), "TexParameteri": (v, u, u, i), "TexParameterfv": (v, u, u, p), "TexImage2D": (v, u, i, i, i, i, i, u, u, p), "PixelStorei": (v, u, i),
    "DepthFunc": (v, u), "ProvokingVertex": (v, u), "DepthMask": (v, C.c_ubyte), "CullFace": (v, u), "ReadPixels": (v, i, i, i, i, u, u, p), "ReadBuffer": (v, u), "DrawElements": (v, u, i, u, p), "DrawArrays": (v, u, i, i),
    "MatrixMode": (v, u), "LoadMatrixf": (v, p), "LoadIdentity": (v,), "VertexPointer": (v, i, u, i, p), "NormalPointer": (v, u, i, p), "ColorPointer": (v, i, u, i, p), "TexCoordPointer": (v, i, u, i, p),
    "EnableClientState": (v, u), "DisableClientState": (v, u), "CopyTexSubImage2D": (v, u, i, i, i, i, i, i, i),
    "TexImage3D": (v, u, i, i, i, i, i, i, u, u, p), "ActiveTexture": (v, u), "ClientActiveTexture": (v, u), "GenerateMipmap": (v, u), "ClearTexImage": (v, u, i, u, u, p),
    "CreateShader": (u, u), "ShaderSource": (v, u, i, p, p), "CompileShader": (v, u), "GetShaderiv": (v, u, u, p), "GetShaderInfoLog": (v, u, i, p, p),
    "CreateProgram": (u,), "DeleteProgram": (v, u), "AttachShader": (v, u, u), "LinkProgram": (v, u), "GetProgramiv": (v, u, u, p), "GetProgramInfoLog": (v, u, i, p, p), "UseProgram": (v, u), "PatchParameteri": (v, u, i),
    "BindAttribLocation": (v, u, u, C.c_char_p), "GetUniformLocation": (i, u, C.c_char_p), "GetActiveUniform": (v, u, u, i, p, p, p, p),
    "Uniform1i": (v, i, i), "Uniform1f": (v, i, f), "Uniform2f": (v, i, f, f), "Uniform3f": (v, i, f, f, f), "Uniform4f": (v, i, f, f, f, f), "Uniform2i": (v, i, i, i), "Uniform3i": (v, i, i, i, i),
    "UniformMatrix4fv": (v, i, i, C.c_ubyte, p), "GenFramebuffers": (v, i, p), "BindFramebuffer": (v, u, u), "FramebufferTexture2D": (v, u, u, u, u, i), "DrawBuffers": (v, i, p),
    "CheckFramebufferStatus": (u, u), "ClearBufferfv": (v, u, i, p), "GenBuffers": (v, i, p), "BindBuffer": (v, u, u), "BufferData": (v, u, C.c_ssize_t, p, u),
    "VertexAttribPointer": (v, u, i, u, C.c_ubyte, i, p), "EnableVertexAttribArray": (v, u), "BindImageTexture": (v, u, u, i, C.c_ubyte, i, u, u), "DispatchCompute": (v, u, u, u), "MemoryBarrier": (v, u),
    "Disablei": (v, u, u), "Enablei": (v, u, u), "BlendFuncSeparate": (v, u, u, u, u), "GenQueries": (v, i, p), "BeginQuery": (v, u, u), "EndQuery": (v, u), "GetQueryObjectui64v": (v, u, u, p),
    "CopyImageSubData": (v, u, u, i, i, i, i, u, u, i, i, i, i, i, i, i),
}
class GL: pass
gl = GL()
def load():
    make_context()
    for n, s in SIG.items():
        t = C.WINFUNCTYPE(*s); a = ogl.wglGetProcAddress(b"gl" + n.encode())
        fn = t(a) if a and a > 3 else t(("gl" + n, ogl))
        setattr(gl, n, fn)
    return C.string_at(gl.GetString(0x1F01)).decode(), C.string_at(gl.GetString(0x1F02)).decode()

def gen(fn):
    x = u(); fn(1, C.byref(x)); return x.value
def check(where):
    e = gl.GetError()
    if e: raise RuntimeError(f"GL error 0x{e:x} at {where}")
