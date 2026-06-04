-- SQL Setup for graphi.qo works
-- CLEANUP: Remove existing tables to ensure type compatibility (UUID based)
DROP TABLE IF EXISTS public.messages;
DROP TABLE IF EXISTS public.resources;
DROP TABLE IF EXISTS public.portfolio;
DROP TABLE IF EXISTS public.tasks;
DROP TABLE IF EXISTS public.invites;
DROP TABLE IF EXISTS public.users;
DROP TABLE IF EXISTS public.settings;

-- 1. Create Users Table
CREATE TABLE public.users (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    name TEXT NOT NULL,
    username TEXT UNIQUE NOT NULL,
    password TEXT NOT NULL,
    role TEXT CHECK (role IN ('admin', 'designer')) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. Create Invites Table
CREATE TABLE public.invites (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    token TEXT UNIQUE NOT NULL,
    role TEXT CHECK (role IN ('admin', 'designer')) NOT NULL,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'used', 'cancelled')),
    used_by UUID REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 3. Create Tasks Table
CREATE TABLE public.tasks (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title TEXT NOT NULL,
    designer_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
    amount INTEGER NOT NULL DEFAULT 0,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'paid')),
    date DATE DEFAULT CURRENT_DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 4. Create Portfolio Table
CREATE TABLE public.portfolio (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    designer_name TEXT,
    category TEXT,
    image_url TEXT,
    created_by UUID REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 5. Create Resources Table
CREATE TABLE public.resources (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    file_url TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_type TEXT,
    category TEXT,
    file_size INTEGER,
    image_url TEXT,
    download_count INTEGER DEFAULT 0,
    uploaded_by UUID REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 6. Create Settings Table for Branding
CREATE TABLE public.settings (
    key TEXT PRIMARY KEY,
    value TEXT,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 7. Create Messages Table for Chat
CREATE TABLE public.messages (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    sender_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
    receiver_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 8. RPC Function for incrementing downloads
CREATE OR REPLACE FUNCTION increment_download(row_id UUID)
RETURNS void AS $$
BEGIN
  UPDATE public.resources
  SET download_count = download_count + 1
  WHERE id = row_id;
END;
$$ LANGUAGE plpgsql;

-- 9. Insert initial admin user with a FIXED ID
-- This ensures your login session remains valid even if you run this script again
INSERT INTO public.users (id, name, username, password, role) 
VALUES ('00000000-0000-0000-0000-000000000001', 'Admin', 'admin', 'admin123', 'admin')
ON CONFLICT (username) DO NOTHING;

-- 10. Disable RLS for all tables
ALTER TABLE public.users DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.invites DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.portfolio DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.resources DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.settings DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages DISABLE ROW LEVEL SECURITY;

-- 11. Storage Policies (Bypass RLS for buckets)
-- This allows the website to upload and download files from 'resources' and 'portfolio' buckets
DO $$
BEGIN
    -- Resources Bucket Policies
    INSERT INTO storage.buckets (id, name, public) VALUES ('resources', 'resources', true) ON CONFLICT (id) DO NOTHING;
    
    -- Delete existing policies to avoid conflicts
    DROP POLICY IF EXISTS "Public Access" ON storage.objects;
    DROP POLICY IF EXISTS "All Access" ON storage.objects;

    -- Create new broad policies for 'resources' bucket
    CREATE POLICY "All Access" ON storage.objects
    FOR ALL
    USING (bucket_id = 'resources')
    WITH CHECK (bucket_id = 'resources');

EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Storage setup skipped or failed. Please ensure storage schema exists.';
END $$;

-- 12. Storage Buckets Instructions
-- Create buckets: 'portfolio' and 'resources' as PUBLIC in Supabase Dashboard.
