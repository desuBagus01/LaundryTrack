import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const PHONE_REGEX = /^[0-9+\-\s()]{8,20}$/;

function jsonResponse(
  status: number,
  payload: Record<string, unknown>,
): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

function isDuplicateEmailError(message: string, status?: number): boolean {
  const normalized = message.toLowerCase();
  return (
    (status === 422 &&
      (normalized.includes("already") || normalized.includes("registered"))) ||
    normalized.includes("already been registered") ||
    normalized.includes("already exists") ||
    normalized.includes("duplicate")
  );
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { status: 200, headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse(405, {
      error: "Metode HTTP tidak diizinkan. Gunakan POST.",
    });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")?.trim() ?? "";
  const supabaseServiceRoleKey =
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";

  if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
    return jsonResponse(500, {
      error: "Konfigurasi server tidak lengkap.",
    });
  }

  const authHeader = req.headers.get("Authorization")?.trim() ?? "";
  if (!authHeader.toLowerCase().startsWith("bearer ")) {
    return jsonResponse(401, {
      error: "Token autentikasi tidak tersedia.",
    });
  }

  const jwt = authHeader.slice(7).trim();
  if (!jwt) {
    return jsonResponse(401, {
      error: "Token autentikasi tidak valid.",
    });
  }

  // Client terpisah menggunakan anon key untuk memverifikasi JWT pemanggil.
  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: {
      headers: {
        Authorization: `Bearer ${jwt}`,
      },
    },
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  // Client administratif terpisah menggunakan service_role hanya di server.
  const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  try {
    const {
      data: { user: callerUser },
      error: authError,
    } = await userClient.auth.getUser(jwt);

    if (authError || !callerUser) {
      return jsonResponse(401, {
        error: "Token autentikasi tidak valid atau sesi telah berakhir.",
      });
    }

    const { data: callerProfile, error: callerProfileError } = await adminClient
      .from("profiles")
      .select("id, role, is_active")
      .eq("id", callerUser.id)
      .maybeSingle();

    if (callerProfileError) {
      return jsonResponse(500, {
        error: "Gagal memverifikasi hak akses Admin.",
      });
    }

    if (
      !callerProfile ||
      callerProfile.role !== "admin" ||
      callerProfile.is_active !== true
    ) {
      return jsonResponse(403, {
        error:
          "Akses ditolak. Hanya Admin aktif yang dapat membuat akun Petugas.",
      });
    }

    let body: Record<string, unknown>;
    try {
      const parsed: unknown = await req.json();
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
        return jsonResponse(400, {
          error: "Format body request tidak valid.",
        });
      }
      body = parsed as Record<string, unknown>;
    } catch {
      return jsonResponse(400, {
        error: "Body request harus berupa JSON yang valid.",
      });
    }

    // Tolak jika client mencoba menetapkan role selain petugas.
    if (body.role !== undefined && body.role !== null) {
      const requestedRole =
        typeof body.role === "string" ? body.role.trim().toLowerCase() : "";
      if (requestedRole !== "petugas") {
        return jsonResponse(403, {
          error:
            "Role tidak dapat ditentukan oleh client. Endpoint ini hanya membuat akun Petugas.",
        });
      }
    }

    if (
      body.phone !== undefined &&
      body.phone !== null &&
      typeof body.phone !== "string"
    ) {
      return jsonResponse(400, {
        error: "Format nomor telepon harus berupa teks.",
      });
    }

    const rawEmail = typeof body.email === "string" ? body.email.trim() : "";
    const email = rawEmail.toLowerCase();
    const password = typeof body.password === "string" ? body.password : "";
    const fullName =
      typeof body.full_name === "string" ? body.full_name.trim() : "";
    const rawPhone = typeof body.phone === "string" ? body.phone.trim() : "";
    const phone = rawPhone.length > 0 ? rawPhone : null;

    if (!email || !EMAIL_REGEX.test(email) || email.length > 254) {
      return jsonResponse(400, {
        error: "Format email tidak valid.",
      });
    }

    if (password.trim().length === 0 || password.length < 6) {
      return jsonResponse(400, {
        error:
          "Password wajib diisi minimal 6 karakter dan tidak boleh hanya berisi spasi.",
      });
    }

    if (password.length > 128) {
      return jsonResponse(400, {
        error: "Password terlalu panjang (maksimal 128 karakter).",
      });
    }

    if (fullName.length < 2) {
      return jsonResponse(400, {
        error: "Nama lengkap wajib diisi minimal 2 karakter.",
      });
    }

    if (phone !== null && !PHONE_REGEX.test(phone)) {
      return jsonResponse(400, {
        error:
          "Format nomor telepon tidak valid. Gunakan 8-20 karakter angka atau tanda +, -, spasi, kurung.",
      });
    }

    const { data: createdAuthData, error: createUserError } =
      await adminClient.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: {
          full_name: fullName,
          phone,
        },
      });

    if (createUserError) {
      if (isDuplicateEmailError(createUserError.message, createUserError.status)) {
        return jsonResponse(409, {
          error: "Email sudah terdaftar. Gunakan alamat email lain.",
        });
      }

      if (createUserError.status === 400 || createUserError.status === 422) {
        return jsonResponse(400, {
          error: "Data akun tidak memenuhi ketentuan autentikasi.",
        });
      }

      return jsonResponse(500, {
        error: "Gagal membuat akun autentikasi Petugas.",
      });
    }

    const createdUserId = createdAuthData?.user?.id;
    if (!createdUserId) {
      return jsonResponse(500, {
        error: "Akun berhasil dibuat tetapi ID pengguna tidak ditemukan.",
      });
    }

    // Trigger handle_new_user() membuat profil awal ber-role 'customer'.
    // Server memperbarui role menjadi 'petugas' secara aman menggunakan service role.
    const { data: updatedProfile, error: updateProfileError } = await adminClient
      .from("profiles")
      .update({
        full_name: fullName,
        phone,
        role: "petugas",
        is_active: true,
      })
      .eq("id", createdUserId)
      .select(
        "id, email, full_name, phone, role, is_active, created_at, updated_at",
      )
      .maybeSingle();

    if (updateProfileError || !updatedProfile) {
      // Kompensasi aman: hanya menghapus akun Auth yang baru saja dibuat pada request ini.
      try {
        await adminClient.auth.admin.deleteUser(createdUserId);
      } catch {
        // Jangan membocorkan detail kegagalan kompensasi ke client.
      }

      return jsonResponse(500, {
        error:
          "Gagal menyelesaikan pembuatan profil Petugas. Operasi telah dibatalkan.",
      });
    }

    return jsonResponse(201, {
      user: updatedProfile,
    });
  } catch {
    return jsonResponse(500, {
      error: "Terjadi kesalahan internal saat memproses permintaan.",
    });
  }
});
